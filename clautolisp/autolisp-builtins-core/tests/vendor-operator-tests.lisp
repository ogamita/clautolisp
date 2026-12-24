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
             :dialect (%test-dialect dialect-name))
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

(test vendor-operator-warns-exactly-once-under-strict
  ;; The ticket's acceptance test: under --strict, a BricsCAD-only operator
  ;; warns once; the second call is silent.
  (with-strict-warnings
  (multiple-value-bind (result stderr)
      (%vendor-run :strict (format nil "~A ~A ~A" +bricscad-call+ +bricscad-call+ +bricscad-call+))
    (is (eql 1 result))
    (is (eql 1 (%occurrences "[vendor-operator]" stderr)) "~S" stderr)
    (is (search "VLE-NTH0 is a BricsCAD-only operator, not portable to strict" stderr)))))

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

(test vendor-operator-silenced-by-the-variable
  (with-strict-warnings
  (multiple-value-bind (result stderr)
      (%vendor-run :strict (format nil "(setq *AUTOLISP-WARN-OUT-OF-DIALECT* nil) ~A" +bricscad-call+))
    (is (eql 1 result))
    (is (not (search "[vendor-operator]" stderr)) "~S" stderr))
  ;; any non-nil value keeps it on
  (multiple-value-bind (result stderr)
      (%vendor-run :strict (format nil "(setq *AUTOLISP-WARN-OUT-OF-DIALECT* T) ~A" +bricscad-call+))
    (declare (ignore result))
    (is (search "[vendor-operator]" stderr)))))

(test vendor-operator-portable-calls-say-nothing
  (multiple-value-bind (result stderr) (%vendor-run :strict "(car (list 1 2)) (+ 1 2)")
    (is (eql 3 result))
    (is (not (search "[vendor-operator]" stderr)))))

(test vendor-operator-is-absent-under-strict
  ;; --strict has the operators of both vendors only: TYPE gives nil, a call
  ;; explains itself, each time, and is that of an undefined function.
  (is (null (%vendor-run :strict "(type vle-nth0)")))
  (is (not (null (%vendor-run :clautolisp "(type vle-nth0)"))))
  (is (null (%vendor-run :strict "(if vle-nth0 1)")))
  (multiple-value-bind (result stderr)
      (%vendor-run :strict (format nil "(setq n 0)
          (repeat 2 (if (vl-catch-all-error-p (vl-catch-all-apply '(lambda () ~A) nil)) (setq n (1+ n))))
          n" +bricscad-call+))
    (is (eql 2 result))
    (is (eql 2 (%occurrences "[vendor-operator]" stderr)) "~S" stderr))
  (is (eq :undefined-function
          (handler-case (%vendor-run :strict +bricscad-call+)
            (clautolisp.autolisp-runtime:autolisp-runtime-error (c)
              (clautolisp.autolisp-runtime:autolisp-runtime-error-code c)))))
  ;; a function of the program with that name is the program's
  (is (eql 7 (%vendor-run :strict "(defun vle-nth0 (l) 7) (vle-nth0 nil)"))))

;;;; clautolisp-error-silent-under-autocad (revised 2026-10-15):
;;;; ERROR is undocumented by both vendors, but BricsCAD has it (pjb, V26
;;;; macOS, 2026-10-15: the message of (error "How do you do") is "How do you
;;;; do"), and AutoCAD 2022 has none. So the spec credits BricsCAD, and
;;;; clautolisp adopts it as its own too: the notice fires only where the
;;;; operator is missing -- AutoCAD, and strict, the portable subset.

(defparameter +error-call+
  "(if (vl-catch-all-error-p (vl-catch-all-apply 'error (list \"x\"))) 1 0)"
  "A trapped call of ERROR: the call happens, the error does not escape.")

(test vendor-operator-error-is-bricscad-and-adopted-by-clautolisp
  (is (eq :bricscad (clautolisp.autolisp-runtime:vendor-only-operator-owner "ERROR"))
      "the spec credits BricsCAD")
  (is (clautolisp.autolisp-runtime:clautolisp-adopted-operator-p "error")))

(test vendor-operator-error-warns-under-autocad-and-strict
  (dolist (dialect '(:autocad :autocad-2022 :strict))
    (multiple-value-bind (result stderr) (%vendor-run dialect +error-call+)
      (is (eql 1 result) "~A: ~S" dialect result)
      (is (eql 1 (%occurrences "ERROR is a BricsCAD-only operator" stderr))
          "~A: ~S" dialect stderr))))

(test vendor-operator-error-is-silent-where-it-exists
  (dolist (dialect '(:bricscad :bricscad-mac :bricscad-v25 :clautolisp :lax))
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

(test trans-spaces-as-measured
  ;; tt-probe.lsp, BricsCAD V25.2 fr_FR / V27.1.07 en_US (2026-12-15).
  (is (string= "(1.0 2.0 3.0)" (%v27-print "(trans '(1 2 3) 0 1)")))
  (is (string= "(1.0 2.0 0.0)" (%v27-print "(trans '(1.0 2.0) 0 2)")))
  (is (string= "nil" (%v27-print "(trans '(1.0 2.0 3.0) 0 4)")))
  (is (string= "(1.0 2.0 3.0)" (%v27-print "(trans '(1.0 2.0 3.0) 0 '(0.0 0.0 1.0))")))
  (is (string= "(2.0 3.0 1.0)" (%v27-print "(trans '(1.0 2.0 3.0) 0 '(1.0 0.0 0.0))")))
  (is (string= "(2.0 3.0 1.0)" (%v27-print "(trans '(1.0 2.0 3.0) 0 '(1.0 0.0 0.0) T)")))
  (is (string= "((2.0 3.0 1.0) (3.0 1.0 2.0))"
               (%v27-print "(progn (entmake '((0 . \"CIRCLE\") (10 1.0 2.0 3.0) (40 . 1.0) (210 1.0 0.0 0.0))) (list (trans '(1.0 2.0 3.0) 0 (entlast)) (trans '(1.0 2.0 3.0) (entlast) 0)))")))
  (is (string= "T" (%v27-print "(vl-catch-all-error-p (vl-catch-all-apply 'trans '((1.0 2.0 3.0) \"x\" 1)))")))
  ;; The UCS moved to (10 0 0) and turned 90 degrees about Z.
  (is (string= "((10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) (2.0 -1.0 3.0) (8.0 1.0 3.0) (2.0 -1.0 3.0) (11.0 2.0 3.0) (8.0 1.0 3.0))"
               (%v27-print "(progn (vl-ucs-entity (entmakex '((0 . \"LINE\") (10 10.0 0.0 0.0) (11 10.0 1.0 0.0)))) (list (getvar \"UCSORG\") (getvar \"UCSXDIR\") (getvar \"UCSYDIR\") (trans '(11.0 2.0 3.0) 0 1) (trans '(1.0 2.0 3.0) 1 0) (trans '(1.0 2.0 3.0) 0 1 T) (trans '(11.0 2.0 3.0) 0 2) (trans '(1.0 2.0 3.0) 1 2)))"))))

(test textbox-oblique-angle-as-measured
  ;; 51 = 0.5 rad moves the right edge by tan(0.5) x the top (tt-probe.lsp).
  (is (string= "T" (%v27-print "(progn (setq a (textbox '((1 . \"ABC\") (40 . 1.0)))) (setq b (textbox '((1 . \"ABC\") (40 . 1.0) (51 . 0.5)))) (and (equal (car a) (car b) 1e-12) (equal (caadr b) (+ (caadr a) (* (/ (sin 0.5) (cos 0.5)) (cadadr a))) 1e-12) (equal (cadadr a) (cadadr b) 1e-12)))")))
  (is (string= "T" (%v27-print "(equal (textbox '((1 . \"ABC\") (40 . 1.0))) (textbox '((1 . \"ABC\") (40 . 1.0) (72 . 1) (73 . 3) (50 . 0.785398163397448) (10 5.0 5.0 0.0))))"))))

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

(test text-first-point-follows-the-alignment-point-as-measured
  ;; entmake-text-alignment-point: tj-probe / tj2-probe, AutoCAD 2022 and
  ;; BricsCAD V25.2 / V27.1 (identical), 2026-12-16. "T" when the 10 / 11 the
  ;; entity stores equal the products' within 1e-6.
  (flet ((check (data expected-10 expected-11)
           (%v27-print
            (format nil "(progn (entmake '~A) (setq d (entget (entlast))) (and (equal (cdr (assoc 10 d)) '~A 1e-6) (equal (cdr (assoc 11 d)) '~A 1e-6)))"
                    data expected-10 expected-11))))
    (macrolet ((is-t (form) `(is (string= "T" ,form) "~A" ',form)))
      (let ((base "(0 . \"TEXT\") (10 1.0 2.0 0.0) (11 5.0 5.0 0.0) (40 . 1.0) (1 . \"ABC\")"))
        (flet ((text (extra) (format nil "(~A ~A)" base extra)))
          (is-t (check (text "") "(1.0 2.0 0.0)" "(0.0 0.0 0.0)"))
          (is-t (check (text "(72 . 1)") "(3.56480218281037 5.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 2)") "(2.12755798090041 5.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(73 . 1)") "(5.0 5.29604365620737 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 1) (73 . 2)") "(3.56480218281037 4.5 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 2) (73 . 3)") "(2.12755798090041 4.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 4) (73 . 3)") "(3.56480218281037 4.5 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 3)") "(1.0 2.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 5)") "(1.0 2.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 1) (50 . 1.5707963267949)") "(5.0 3.56480218281037 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 1) (41 . 2.0)") "(2.12960436562074 5.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check (text "(72 . 1) (51 . 0.5)") "(3.56480218281037 5.0 0.0)" "(5.0 5.0 0.0)"))
          (is-t (check "((0 . \"TEXT\") (10 2.0 3.0 0.0) (40 . 1.0) (1 . \"ABC\") (72 . 1))"
                       "(-1.43519781718963 0.0 0.0)" "(0.0 0.0 0.0)"))
          (is-t (check "((0 . \"TEXT\") (10 1.0 2.0 0.0) (11 5.0 5.0 0.0) (40 . 1.0) (1 . \"\") (72 . 1))"
                       "(5.0 5.0 0.0)" "(5.0 5.0 0.0)"))
          ;; an ATTDEF aligns its tag, vertically by 74
          (is-t (check "((0 . \"ATTDEF\") (10 1.0 2.0 0.0) (11 5.0 5.0 0.0) (40 . 1.0) (1 . \"ABC\") (3 . \"Prompt\") (2 . \"TAG\") (70 . 0) (72 . 1) (74 . 2))"
                       "(3.56412005457026 4.5 0.0)" "(5.0 5.0 0.0)"))))
      ;; ENTMOD follows the new string and the new 11, and ignores a new 10
      (is-t (%v27-print "(progn (entmake '((0 . \"TEXT\") (10 0.0 0.0 0.0) (11 5.0 5.0 0.0) (40 . 1.0) (1 . \"ABC\") (72 . 1))) (setq e (entlast) d (entget e)) (entmod (subst '(1 . \"WWWW\") (assoc 1 d) d)) (setq a (cdr (assoc 10 (entget e))) d (entget e)) (entmod (subst '(11 20.0 20.0 0.0) (assoc 11 d) d)) (setq d (entget e)) (entmod (subst '(10 0.0 0.0 0.0) (assoc 10 d) d)) (and (equal a '(2.36289222373806 5.0 0.0) 1e-6) (equal (cdr (assoc 10 (entget e))) '(17.3628922237381 20.0 0.0) 1e-6)))"))
      ;; the TEXT command, centered on 5,5
      (is-t (%v27-print "(progn (command \"_.TEXT\" \"_J\" \"_C\" \"5,5\" \"1\" \"0\" \"ABC\") (equal (cdr (assoc 10 (entget (entlast)))) '(3.56480218281037 5.0 0.0) 1e-6))")))))

(defun %acad0-print (expression)
  "(vl-prin1-to-string EXPRESSION's value) under autocad-2022 at LISPSYS 0 on a
fresh cador -- ERR when it signals --, LISPSYS put back to 1 after."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-string-output-stream)))
    (autolisp-string-value
     (run-autolisp-string
      (format nil "(progn (setvar \"LISPSYS\" 0) (setq r (vl-catch-all-apply (function (lambda () ~A)))) (setvar \"LISPSYS\" 1) (vl-prin1-to-string (if (vl-catch-all-error-p r) 'ERR r)))"
              expression)
      :setup-fn #'%install-cador-and-core
      :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :autocad-2022)))))

(test chr-and-vl-list-string-codes-as-measured
  ;; vl-list-string-astral-code-autocad: ls-probe, AutoCAD 2022 accoreconsole
  ;; at LISPSYS 0 and BricsCAD V25.2 Windows, 2026-12-17.
  ;; AutoCAD, LISPSYS 0: VL-LIST->STRING refuses a code past a byte, CHR
  ;; keeps the byte, a negative one too; (chr 0) is "".
  (is (string= "(255)" (%acad0-print "(vl-string->list (vl-list->string '(255)))")))
  (is (string= "ERR" (%acad0-print "(vl-list->string '(256))")))
  (is (string= "ERR" (%acad0-print "(vl-list->string '(65 128512 66))")))
  (is (string= "ERR" (%acad0-print "(vl-list->string '(-1))")))
  (is (string= "(0)" (%acad0-print "(vl-string->list (chr 256))")))
  (is (string= "(255)" (%acad0-print "(vl-string->list (chr -1))")))
  (is (string= "(128)" (%acad0-print "(vl-string->list (chr -128))")))
  (is (string= "(0)" (%acad0-print "(vl-string->list (chr -256))")))
  (is (string= "\"\"" (%acad0-print "(chr 0)")))
  ;; BricsCAD Windows: 16 bits, negative codes too; (chr 0) is "".
  (is (string= "(65535)" (%v27-print "(vl-string->list (vl-list->string '(-1)))")))
  (is (string= "(65408)" (%v27-print "(vl-string->list (chr -128))")))
  (is (string= "(65280)" (%v27-print "(vl-string->list (chr -256))")))
  (is (string= "\"\"" (%v27-print "(chr 0)"))))

(test autocad-shows-its-predefined-symbols-in-their-own-case
  ;; autocad-symbol-case-preserved: AutoCAD 2022 accoreconsole, 2026-12-17 --
  ;; 3240 predefined symbols show the case they were defined with; reading
  ;; stays case-insensitive. BricsCAD V25.2 upper-cases them all.
  (is (string= "(\"vla-get-Name\" \"vlax-vbEmpty\" \"acTopLeft\" \":VLR-modified\" \"CAR\" \"variant\" \"MYSYM\" T)"
               (%acad0-print "(progn (vl-load-com) (list (vl-symbol-name 'vla-get-name) (vl-symbol-name (read \"VLAX-VBEMPTY\")) (vl-prin1-to-string 'actopleft) (vl-symbol-name ':vlr-modified) (vl-symbol-name 'car) (vl-symbol-name 'variant) (vl-symbol-name 'mysym) (eq (read \"vla-get-name\") 'VLA-GET-NAME)))")))
  (is (string= "(\"VLA-GET-NAME\" \"VLAX-VBEMPTY\" \"ACTOPLEFT\")"
               (%v27-print "(list (vl-symbol-name 'vla-get-name) (vl-symbol-name 'vlax-vbempty) (vl-prin1-to-string 'actopleft))"))))

;;;; deferred-autocad-function-lambda-variable-call: function objects
;;;; (SUBR / USUBR) against designators (symbol, lambda list), measured in
;;;; loaded code on AutoCAD 2022 accoreconsole (LISPSYS 0) and BricsCAD V25.2
;;;; Windows, 2026-12-18 (probes/sunset/probe-function-values.lsp).

(defun %dialect-print (dialect source)
  "(values (vl-prin1-to-string SOURCE's value, ERR when it signals) STDERR)
under DIALECT on a fresh cador."
  (reset-autolisp-symbol-table)
  (let* ((*error-output* (make-string-output-stream))
         (value (autolisp-string-value
                 (run-autolisp-string
                  (format nil "(progn (setq r (vl-catch-all-apply (function (lambda () ~A)))) (vl-prin1-to-string (if (vl-catch-all-error-p r) 'ERR r)))"
                          source)
                  :setup-fn #'%install-cador-and-core
                  :dialect (%test-dialect dialect)))))
    (values value (get-output-stream-string *error-output*))))

(defun %count-substring (needle haystack)
  (loop with start = 0
        for hit = (search needle haystack :start2 start)
        while hit count t do (setf start (1+ hit))))

(test autocad-function-values-as-measured
  ;; Only a direct call takes a function object; only APPLY, MAPCAR and the
  ;; like take a designator.
  (dolist (case '(("(progn (setq f (lambda (x) (* x 10))) (f 2))" "20")
                  ("(progn (defun g (x) (* x 10)) (setq f g) (f 2))" "20")
                  ("(mapcar (function (lambda (x) (* x 10))) '(1 2))" "(10 20)")
                  ("(mapcar '(lambda (x) (* x 10)) '(1 2))" "(10 20)")
                  ("(apply '+ '(1 2))" "3")
                  ("(eval (list + 1 2))" "3")
                  ("(progn (setq f (function (lambda (x) (* x 10)))) (f 2))" "ERR")
                  ("(progn (setq f '(lambda (x) (* x 10))) (f 2))" "ERR")
                  ("(mapcar (lambda (x) (* x 10)) '(1 2))" "ERR")
                  ("(apply + '(1 2))" "ERR")
                  ("(mapcar car '((1) (2)))" "ERR")
                  ("(vl-sort '(3 1 2) (lambda (a b) (< a b)))" "ERR")
                  ("(vl-member-if (lambda (x) (= x 2)) '(1 2))" "ERR")
                  ("(progn (setq f (lambda (x) (= x 2))) (vl-remove-if f '(1 2)))" "ERR")))
    (is (string= (second case) (%acad0-print (first case))) "~A" (first case))))

(test bricscad-function-values-as-measured
  ;; BricsCAD refuses only a quoted lambda called directly and EVAL of a
  ;; function-object operator.
  (dolist (case '(("(progn (setq f (function (lambda (x) (* x 10)))) (f 2))" "20")
                  ("(mapcar (lambda (x) (* x 10)) '(1 2))" "(10 20)")
                  ("(apply + '(1 2))" "3")
                  ("(vl-sort '(3 1 2) (lambda (a b) (< a b)))" "(1 2 3)")
                  ("(eval (list '+ 1 2))" "3")
                  ("(progn (setq f '(lambda (x) (* x 10))) (f 2))" "ERR")
                  ("('(lambda (x) (* x 10)) 2)" "ERR")
                  ("(eval (list + 1 2))" "ERR")))
    (is (string= (second case) (%dialect-print :bricscad-v25 (first case)))
        "~A" (first case))))

(test strict-warns-on-non-portable-function-values-at-the-use
  ;; strict and lax run all of it; strict (in the warn mode) and
  ;; clautolisp warn, naming the form the value came from; lax is silent.
  (with-strict-warnings
  (let ((program "(progn (setq lo (function (lambda () 'lo))) (setq hi (lambda () 'hi)) (list (lo) (lo) (apply hi nil) (mapcar 1+ '(1)) (eval (list hi))))"))
    (multiple-value-bind (value stderr) (%dialect-print :strict program)
      (is (string= "(LO LO HI (2) HI)" value))
      (is (= 1 (%count-substring "[function-list-called]" stderr)) "~A" stderr)
      (is (search "(function (LAMBDA nil (QUOTE LO)))" stderr) "~A" stderr)
      (is (search "[function-object-argument]" stderr) "~A" stderr)
      (is (search "APPLY is given (LAMBDA nil (QUOTE HI))" stderr) "~A" stderr)
      (is (search "MAPCAR is given #<SUBR 1+>" stderr) "~A" stderr)
      (is (search "[function-object-operator]" stderr) "~A" stderr))
    (dolist (dialect '(:lax :clautolisp))
      (multiple-value-bind (value stderr) (%dialect-print dialect program)
        (is (string= "(LO LO HI (2) HI)" value) "~A" dialect)
        (is (eq (eq dialect :lax) (not (search "[function-" stderr))) "~A: ~A" dialect stderr))))))

(test autocad-defun-q-list-functions-as-measured
  ;; defun-q-function-is-a-list: the DEFUN-Q part of
  ;; defunq-alias-optkw-probe.lsp on AutoCAD 2022 accoreconsole (LISPSYS 0),
  ;; 2026-12-18. A list function is called directly and through its name;
  ;; given as a VALUE to APPLY / MAPCAR it is "bad argument type".
  (let ((dq "(defun-q dq (a / b) (setq b 1) (+ a b))"))
    (dolist (case `((,(format nil "(progn ~A (dq 2))" dq) "3")
                    (,(format nil "(progn ~A (apply 'dq '(5)))" dq) "6")
                    (,(format nil "(progn ~A (mapcar 'dq '(1 2)))" dq) "(2 3)")
                    (,(format nil "(progn ~A (apply dq '(5)))" dq) "ERR")
                    (,(format nil "(progn ~A (mapcar dq '(1 2)))" dq) "ERR")
                    ("(apply '((x) (* x 10)) '(2))" "ERR")
                    ("(progn (setq dl '((x) (* x 3))) (dl 4))" "12")
                    ("((quote ((x) (* x 2))) 3)" "6")))
      (is (string= (second case) (%acad0-print (first case))) "~A" (first case)))))

(test list-function-as-a-value-warns-under-strict
  (with-strict-warnings
  (multiple-value-bind (value stderr)
      (%dialect-print :strict "(progn (defun-q dq (a) (* a 2)) (apply dq '(5)))")
    (is (string= "10" value))
    (is (search "[list-function-argument]" stderr) "~A" stderr))
  (multiple-value-bind (value stderr)
      (%dialect-print :bricscad-v25 "(progn (defun-q dq (a) (* a 2)) (apply dq '(5)))")
    (is (string= "10" value))
    (is (search "[list-function-argument]" stderr) "~A" stderr))))

;;;; windows-runner-sunset-probe-campaign B10 / B11, measured 2026-12-18 in
;;;; GUI AutoCAD 2022 and GUI BricsCAD V25.2 (probes/sunset/
;;;; probe-gui-b10-b11.lsp) and AutoCAD 2022 accoreconsole (reactors).

(test express-tools-string-utilities-as-measured
  (dolist (case '(("(list (acet-str-find \"b\" \"abcb\") (acet-str-find \"z\" \"abc\") (acet-str-find \"a\" \"abc\"))" "(2 nil 1)")
                  ("(acet-str-find \"B\" \"abc\" T)" "2")
                  ("(acet-str-replace \"a\" \"x\" \"banana\")" "\"bxnxnx\"")
                  ("(acet-str-format \"%1 and %2\" \"one\" \"two\")" "\"one and two\"")
                  ("(list (acet-str-equal \"a\" \"A\") (acet-str-equal \"a\" \"b\"))" "(T nil)")
                  ("(list (acet-str-wcmatch \"ABC\" \"a*\") (acet-str-wcmatch \"abc\" \"x*\"))" "(T nil)")
                  ("(acet-str-to-list \",\" \"a,b,,c\")" "(\"a\" \"b\" \"\" \"c\")")
                  ("(acet-list-remove-duplicates '(1 2 1 3 2) nil)" "(1 2 3)")
                  ("(acet-sys-lasterr)" "0")
                  ("(type (acet-sys-procid))" "INT")))
    (is (string= (second case) (%dialect-print :autocad-2022 (first case))) "~A" (first case)))
  ;; the products disagree on ACET-STR-COLLATE's sign
  (is (string= "(-1 1 0)" (%dialect-print :autocad-2022 "(list (acet-str-collate \"a\" \"b\") (acet-str-collate \"b\" \"a\") (acet-str-collate \"a\" \"a\"))")))
  (is (string= "(1 -1 0)" (%dialect-print :bricscad-v25 "(list (acet-str-collate \"a\" \"b\") (acet-str-collate \"b\" \"a\") (acet-str-collate \"a\" \"a\"))"))))

(test reactors-as-measured
  ;; a callback is called (REACTOR ARGS); the reaction name is current inside
  (is (string= "((:VLR-commandWillStart (\"LINE\") VLR-Command-Reactor) (:VLR-commandEnded (\"LINE\") VLR-Command-Reactor))"
               (%dialect-print :autocad-2022 "(progn (defun cb2 (r a) (setq got (cons (list (vlr-current-reaction-name) a (type r)) got))) (setq got nil) (setq r (vlr-command-reactor \"dd\" '((:vlr-commandWillStart . cb2) (:vlr-commandEnded . cb2)))) (command \"_LINE\" '(0 0) '(2 2) \"\") (vlr-remove r) (reverse got))")))
  ;; an editor reactor takes the command events too
  (is (string= "(:VLR-commandWillStart :VLR-commandEnded)"
               (%dialect-print :autocad-2022 "(progn (defun cb (r a) (setq got (cons (vlr-current-reaction-name) got))) (setq got nil) (setq e (vlr-editor-reactor \"g\" '((:vlr-commandWillStart . cb) (:vlr-commandEnded . cb)))) (command \"_LINE\" '(0 0) '(2 2) \"\") (vlr-remove e) (reverse got))")))
  ;; data is any object; printing, TYPE, VLR-TYPE, VLR-REACTIONS
  (is (string= "(\"d\" 42 \"#<VLR-Command-Reactor>\" :VLR-Command-Reactor ((:VLR-commandWillStart . CB)))"
               (%dialect-print :autocad-2022 "(progn (defun cb (r a) nil) (setq r (vlr-command-reactor \"d\" '((:vlr-commandWillStart . cb)))) (setq e (vlr-editor-reactor 42 nil)) (list (vlr-data r) (vlr-data e) (vl-prin1-to-string r) (vlr-type r) (vlr-reactions r)))")))
  (is (string= "(19 :VLR-Linker-Reactor)" (%dialect-print :autocad-2022 "(list (length (vlr-types)) (car (vlr-types)))")))
  (is (string= "(19 :VLR-EDITOR-REACTOR)" (%dialect-print :bricscad-v25 "(list (length (vlr-types)) (car (vlr-types)))")))
  ;; BricsCAD refuses an empty callback list, AutoCAD takes it
  (is (string= "ERR" (%dialect-print :bricscad-v25 "(vlr-command-reactor nil nil)")))
  (is (string= "VLR-Command-Reactor" (%dialect-print :autocad-2022 "(type (vlr-command-reactor nil nil))"))))

;;;; deferred-object-reactor-owner: object reactors, measured in GUI AutoCAD
;;;; 2022 and GUI BricsCAD V25.2 (probes/sunset/probe-object-reactor-*.lsp).

(defparameter +object-reactor-program+
  "(progn (vl-load-com)
     (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (setq e1 (vlax-ename->vla-object (entlast)))
     (entmake '((0 . \"LINE\") (10 5.0 0.0 0.0) (11 6.0 1.0 0.0))) (setq e2 (vlax-ename->vla-object (entlast)))
     (defun cb3 (owner reactor args) (setq log (cons (list 'cb3 (vlr-current-reaction-name) (cond ((equal owner e1) 'e1) ((equal owner e2) 'e2)) (type reactor) args) log)))
     (defun cb2 (a b) (setq log (cons (list 'cb2 (type a) (type b)) log)))
     (setq log nil)
     (setq r3 (vlr-object-reactor (list e1) \"d3\" '((:vlr-modified . cb3))))
     (setq r2 (vlr-object-reactor (list e1) \"d2\" '((:vlr-modified . cb2))))
     (vla-put-color e2 2)
     (setq other log log nil)
     (vla-put-color e1 1)
     (setq put log log nil)
     (command \"_CHPROP\" (vlax-vla-object->ename e1) \"\" \"_C\" \"4\" \"\")
     (setq chprop log log nil)
     (vlr-owner-add r3 e2) (vla-put-color e2 5)
     (setq added log)
     (vlr-remove r3) (vlr-remove r2)
     (list other (reverse put) (reverse chprop) (reverse added)))")

(test object-reactors-as-measured
  ;; (OWNER REACTOR ARGS), for the reactor's owners only, at once; AutoCAD
  ;; drops a two-parameter callback, BricsCAD passes it the first two
  (is (string= "(nil ((CB3 :VLR-modified E1 VLR-Object-Reactor nil)) ((CB3 :VLR-modified E1 VLR-Object-Reactor nil)) ((CB3 :VLR-modified E2 VLR-Object-Reactor nil)))"
               (%dialect-print :autocad-2022 +object-reactor-program+)))
  (is (string= "(NIL ((CB3 :VLR-MODIFIED E1 VLR-OBJECT-REACTOR NIL) (CB2 VLA-OBJECT VLR-OBJECT-REACTOR)) ((CB3 :VLR-MODIFIED E1 VLR-OBJECT-REACTOR NIL) (CB2 VLA-OBJECT VLR-OBJECT-REACTOR)) ((CB3 :VLR-MODIFIED E2 VLR-OBJECT-REACTOR NIL)))"
               (%dialect-print :bricscad-v25 +object-reactor-program+))))

;;;; deferred-acet-regex: ACET-STR-FIND / -REPLACE with the REGEX flag, in
;;;; each product's syntax (acet-regex.lisp), as measured in GUI AutoCAD 2022
;;;; and GUI BricsCAD V25.2 (probes/sunset/probe-acet-regex-*.lsp: 267 answers,
;;;; all reproduced but AutoCAD's [^...] replacement overrun).

(test acet-regex-follows-each-product
  (flet ((check (dialect cases)
           (dolist (case cases)
             (is (string= (second case) (%dialect-print dialect (first case)))
                 "~A: ~A" dialect (first case)))))
    ;; AutoCAD: a small regular-expression engine
    (check :autocad-2022
           '(("(acet-str-find \"a.c\" \"xxabcx\" nil T)" "3")
             ("(acet-str-find \"a.b\" \"a\nb\" nil T)" "1")
             ("(acet-str-find \"a*a\" \"baaa\" nil T)" "2")
             ("(acet-str-find \"a+ab\" \"xaaab\" nil T)" "2")
             ("(acet-str-find \"[^a-c]\" \"abcd\" nil T)" "4")
             ("(acet-str-find \"\\\\d+\" \"ab12\" nil T)" "nil")
             ("(acet-str-find \"a?c\" \"xa?cx\" nil T)" "2")
             ("(acet-str-find \"(ab)\" \"x(ab)\" nil T)" "2")
             ("(acet-str-find \"^ab$\" \"ab\" nil T)" "1")
             ("(acet-str-find \"a^b\" \"xa^b\" nil T)" "nil")
             ("(acet-str-find \"a\\\\.c\" \"abc a.c\" nil T)" "5")
             ("(acet-str-find \"*a\" \"b*a\" nil T)" "-1")
             ("(acet-str-find \"[ab\" \"x[ab\" nil T)" "-1")
             ("(acet-str-find \"[A-C]\" \"xb\" T T)" "nil")
             ("(acet-str-find \"A.C\" \"xabc\" T T)" "2")
             ("(acet-str-replace \"an+\" \"X\" \"bannana\" nil T)" "\"bXXa\"")
             ("(acet-str-replace \"a.*\" \"X\" \"xabab\" nil T)" "\"xX\"")
             ("(acet-str-replace \"^a\" \"x\" \"aaa\" nil T)" "\"xaa\"")
             ("(acet-str-replace \"b\" \"[$&]\" \"abc\" nil T)" "\"a[$&]c\"")
             ("(acet-str-replace \"b\" \"\\\\1\" \"abc\" nil T)" "\"ac\"")
             ("(acet-str-replace \"+\" \"X\" \"a+b\" nil T)" "\"a+b\"")
             ;; an empty match is not replaced (AutoCAD hangs there)
             ("(acet-str-replace \"x*\" \"-\" \"ab\" nil T)" "\"ab\"")))
    ;; BricsCAD: wildcards
    (check :bricscad-v25
           '(("(acet-str-find \"a.c\" \"xxabcx\" nil T)" "nil")
             ("(acet-str-find \"a.c\" \"xa-cx\" nil T)" "2")
             ("(acet-str-find \"#\" \"ab3\" nil T)" "3")
             ("(acet-str-find \"?\" \"ab\" nil T)" "1")
             ("(acet-str-find \"*a\" \"b*a\" nil T)" "2")
             ("(acet-str-find \"x,b\" \"ab\" nil T)" "2")
             ("(acet-str-find \"~a\" \"aab\" nil T)" "3")
             ("(acet-str-find \"[^a-c]\" \"abcd\" nil T)" "1")
             ("(acet-str-find \"^ab\" \"abab\" nil T)" "nil")
             ("(acet-str-find \"[A-C]\" \"xb\" T T)" "2")
             ("(acet-str-find \"\" \"abc\" nil T)" "nil")
             ("(acet-str-replace \"ab*\" \"X\" \"abab\" nil T)" "\"Xb\"")
             ("(acet-str-replace \"a.*\" \"X\" \"xabab\" nil T)" "\"xXb\"")
             ("(acet-str-replace \"[~0-9]\" \"X\" \"a1b\" nil T)" "\"X1X\"")
             ("(acet-str-replace \"#\" \"X\" \"a1b2\" nil T)" "\"aXbX\"")
             ("(acet-str-replace \"^a\" \"x\" \"aaa\" nil T)" "\"xaa\"")
             ("(acet-str-replace \"[0-9]+\" \"#\" \"a1b22\" nil T)" "\"a1b22\"")))))

;;;; drawing-database-api 17g: ObjectDBX side documents, measured in GUI
;;;; AutoCAD 2022 and GUI BricsCAD V25.2 (probes/sunset/probe-objectdbx.lsp).

(defun %objectdbx-program (directory)
  (format nil "(progn (vl-load-com) (setq acad (vlax-get-acad-object))
     (setq d1 (vla-getinterfaceobject acad \"ObjectDBX.AxDbDocument.24\"))
     (setq new (list (vla-get-name d1) (vla-get-count (vla-get-modelspace d1)) (vla-get-count (vla-get-layers d1))))
     (setq l (vla-addline (vla-get-modelspace d1) (vlax-3d-point '(0 0 0)) (vlax-3d-point '(10 0 0))))
     (vla-add (vla-get-layers d1) \"DBXLAYER\") (vla-put-layer l \"DBXLAYER\")
     (setq eg (cdr (assoc 0 (entget (vlax-vla-object->ename l)))))
     (setq ss (ssget \"_X\" '((8 . \"DBXLAYER\"))))
     (vla-saveas d1 \"~Aside.dxf\") (vlax-release-object d1)
     (setq d2 (vla-getinterfaceobject acad \"ObjectDBX.AxDbDocument.24\"))
     (vla-open d2 \"~Aside.dxf\")
     (setq ms nil) (vlax-for e (vla-get-modelspace d2) (setq ms (cons (list (vla-get-objectname e) (vla-get-layer e)) ms) last e))
     (setq la nil) (vlax-for e (vla-get-layers d2) (setq la (cons (vla-get-name e) la)))
     (list new eg ss (reverse ms) (reverse la) (cdr (assoc 0 (entget (vlax-vla-object->ename last))))
           (vla-get-count (vla-get-documents acad))
           (vl-catch-all-error-p (vl-catch-all-apply 'vla-open (list d2 \"~Anosuch.dxf\")))
           (vl-catch-all-error-p (vl-catch-all-apply 'vla-get-fullname (list d2)))))"
          directory directory directory))

(test objectdbx-side-documents-as-measured
  (let ((dir (format nil "~Aclal-dbx-test-~D/" (namestring (uiop:temporary-directory))
                    (random 100000000 (make-random-state t)))))
    (ensure-directories-exist dir)
    (unwind-protect
         (dolist (dialect '(:autocad-2022 :bricscad-v25))
           (is (string-equal
                "((\"\" 0 1) \"LINE\" nil ((\"AcDbLine\" \"DBXLAYER\")) (\"0\" \"DBXLAYER\") \"LINE\" 1 T T)"
                (substitute #\Space #\Newline
                            (%dialect-print dialect (%objectdbx-program dir))))
               "~A" dialect))
      (uiop:delete-directory-tree (pathname dir) :validate t :if-does-not-exist :ignore)))
  ;; the ProgIDs: AutoCAD only its own release's, BricsCAD the bare name too
  (is (string= "ERR" (%dialect-print :autocad-2022 "(progn (vl-load-com) (vla-getinterfaceobject (vlax-get-acad-object) \"ObjectDBX.AxDbDocument\"))")))
  (is (string= "VLA-OBJECT" (%dialect-print :bricscad-v25 "(progn (vl-load-com) (type (vla-getinterfaceobject (vlax-get-acad-object) \"ObjectDBX.AxDbDocument\")))"))))

;;;; reactor-events-missed-by-com-edits: the events of a change, whatever makes it,
;;;; measured on GUI AutoCAD 2022 and BricsCAD V25.2 / V27.1
;;;; (probes/sunset/probe-com-edit-reactors.lsp).

(defparameter +entity-events-program+
  "(progn (vl-load-com)
     (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))
     (setq a (entlast) va (vlax-ename->vla-object a) log nil
           p0 (vlax-3d-point 0.0 0.0 0.0) p1 (vlax-3d-point 1.0 0.0 0.0))
     (defun name (x) (cond ((equal x a) \"A\") ((equal x va) \"VA\") ((= (type x) 'ENAME) \"NEW\") (t \"?\")))
     (defun cr-ob (owner reactor args)
       (setq log (cons (strcat \"O \" (name owner) \" \" (vl-princ-to-string (vlr-current-reaction-name)) (if args \" NEW\" \"\")) log)))
     (defun cr-db (reactor args)
       (setq log (cons (strcat \"D \" (name (cadr args)) \" \" (vl-princ-to-string (vlr-current-reaction-name))
                               (if (and (= 2 (length args)) (= (type (car args)) 'VLA-OBJECT)) \"\" \" BAD\")) log)))
     (setq r1 (vlr-acdb-reactor \"db\" (mapcar '(lambda (e) (cons e 'cr-db))
        '(:vlr-objectappended :vlr-objectunappended :vlr-objectreappended :vlr-objectopenedformodify :vlr-objectmodified :vlr-objecterased :vlr-objectunerased)))
           r2 (vlr-object-reactor (list va) \"ob\" (mapcar '(lambda (e) (cons e 'cr-ob))
        '(:vlr-cancelled :vlr-copied :vlr-erased :vlr-unerased :vlr-goodbye :vlr-openedformodify :vlr-modified :vlr-subobjmodified :vlr-modifyundone :vlr-modifiedxdata :vlr-unappended :vlr-reappended :vlr-objectclosed))))
     ~A
     (setq log nil)
     ~A
     (vlr-remove r1) (vlr-remove r2)
     (apply 'strcat (mapcar '(lambda (s) (strcat s \"; \")) (reverse log))))"
  "PRELUDE and SOURCE to fill in; its value is the events of SOURCE, in order.")

(defun %entity-events (dialect source &optional (prelude ""))
  "The events of SOURCE, a list of strings in lower case without \":vlr-\"."
  (let* ((printed (%dialect-print dialect (format nil +entity-events-program+ prelude source)))
         (text (remove #\" (string-downcase printed))))
    (loop with start = 0
          for end = (search "; " text :start2 start)
          while end
          collect (let* ((event (subseq text start end))
                         (at (search ":vlr-" event)))
                    (concatenate 'string (subseq event 0 at) (subseq event (+ at 5))))
          do (setf start (+ end 2)))))

(defparameter +change-events+
  '("o va openedformodify" "d a objectopenedformodify" "o va modified"
    "d a objectmodified" "o va objectclosed"))

(defun %erase-events (erased)
  (list "o va openedformodify" "d a objectopenedformodify"
        (format nil "o va ~A" erased) "o va modified"
        (format nil "d a object~A" erased) "o va objectclosed"))

(test every-change-of-an-entity-notifies-alike
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (dolist (source '("(vla-move va p0 p1)" "(vla-move va p0 p0)" "(vla-rotate va p0 0.5)"
                      "(vla-put-color va 1)" "(vla-put-startpoint va p1)"
                      "(command \"_.MOVE\" a \"\" \"0,0\" \"1,1\")"))
      (is (equal +change-events+ (%entity-events dialect source)) "~S ~A: ~S"
          dialect source (%entity-events dialect source))))
  ;; the same value again: AutoCAD notifies, BricsCAD does not
  (is (equal +change-events+ (%entity-events :autocad-2022 "(vla-put-color va 1)" "(vla-put-color va 1)")))
  (is (equal '() (%entity-events :bricscad-v27 "(vla-put-color va 1)" "(vla-put-color va 1)"))))

(test entmod-notifies-of-the-extended-data-too
  (let ((xdata (append (subseq +change-events+ 0 2) (list "o va modifiedxdata")
                       (nthcdr 2 +change-events+))))
    (is (equal +change-events+ (%entity-events :autocad-2022 "(entmod (entget a))")))
    (is (equal xdata (%entity-events :bricscad-v27 "(entmod (entget a))")))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (is (equal xdata (%entity-events dialect "(entmod (list (cons -1 a) '(0 . \"LINE\") '(-3 (\"CRAPP\" (1000 . \"x\")))))"
                                       "(regapp \"CRAPP\")"))))))

(test an-erasure-notifies-the-owner-s-reactor-by-its-own-event
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (equal (%erase-events "erased") (%entity-events dialect "(entdel a)")))
    (is (equal (%erase-events "unerased") (%entity-events dialect "(entdel a)" "(entdel a)")))
    (is (equal (%erase-events "erased") (%entity-events dialect "(vla-delete va)")))
    (is (equal (%erase-events "erased") (%entity-events dialect "(command \"_.ERASE\" a \"\")")))))

(test a-new-entity-is-appended-then-modified
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (equal '("d new objectappended" "d new objectmodified")
               (%entity-events dialect "(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))")))
    (is (equal '("o va copied new" "d new objectappended" "d new objectmodified")
               (%entity-events dialect "(vla-copy va)")))
    ;; one more objectModified for the displacement, at the end of the command
    (is (equal '("o va copied new" "d new objectappended" "d new objectmodified"
                 "d new objectopenedformodify" "d new objectmodified")
               (%entity-events dialect "(command \"_.COPY\" a \"\" \"0,0\" \"2,2\" \"\")")))))

(test setbulge-notifies
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (equal '("d new objectopenedformodify" "d new objectmodified")
               (%entity-events dialect "(vla-setbulge pl 0 0.5)"
                               "(progn (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbPolyline\") (90 . 2) (70 . 0) (10 0.0 0.0) (10 1.0 0.0)))
                                       (setq pl (vlax-ename->vla-object (entlast))))")))))

;;;; activex-emulation-1: answers that were nil or T for lack of an implementation,
;;;; measured on AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-activex-step1.lsp, -step1b.lsp, probe-property-values.lsp).

(defparameter +activex-prelude+
  "(vl-load-com) (setq doc (vla-get-activedocument (vlax-get-acad-object)) ms (vla-get-modelspace doc) tss (vla-get-textstyles doc)) "
  "The document, its model space and its text styles.")

(defun %activex-print (dialect source)
  "SOURCE's value after +ACTIVEX-PRELUDE+, printed; ERR for an error."
  (values (%dialect-print dialect (concatenate 'string +activex-prelude+ source))))

(test text-styles-are-a-live-collection
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (flet ((is-print (expected source)
             (is (equal expected (%activex-print dialect source)) "~A: ~A" dialect source)))
      (is-print "(1 \"Standard\")" "(list (vla-get-count tss) (vla-get-name (vla-item tss 0)))")
      ;; the same values through ActiveX and through the table
      (is-print "(0.8 2.5 0.1 \"txt.shx\" 2)"
                "(setq s (vla-add tss \"AXS\")) (vla-put-width s 0.8) (vla-put-height s 2.5) (vla-put-obliqueangle s 0.1) (vla-put-fontfile s \"txt.shx\") (vla-put-textgenerationflag s 2) (mapcar '(lambda (c) (cdr (assoc c (tblsearch \"STYLE\" \"AXS\")))) '(41 40 50 3 71))")
      (is-print "(\"AXS\" \"b.shx\" \"\" 1.5 0.9)"
                "(entmake '((0 . \"STYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbTextStyleTableRecord\") (2 . \"AXS\") (70 . 0) (40 . 1.5) (41 . 0.9) (3 . \"b.shx\"))) (setq s (vla-item tss \"axs\")) (list (vla-get-name s) (vla-get-fontfile s) (vla-get-bigfontfile s) (vla-get-height s) (vla-get-width s))")
      ;; the current style
      (is-print "(\"Standard\" \"AXS\")"
                "(setq old (vla-get-name (vla-get-activetextstyle doc))) (vla-put-activetextstyle doc (vla-add tss \"AXS\")) (list old (getvar \"TEXTSTYLE\"))")
      (is-print "nil" "(vla-delete (vla-add tss \"AXS\")) (tblsearch \"STYLE\" \"AXS\")")
      (is-print "ERR" "(vla-item tss \"NOSUCH\")")
      (is-print "nil" "(vla-put-height (vla-add tss \"AXS\") 1.0)")))
  ;; a new style's height, and a width of zero
  (is (equal "0.0" (%activex-print :autocad-2022 "(vla-get-height (vla-add tss \"AXS\"))")))
  (is (equal "0.2" (%activex-print :bricscad-v27 "(vla-get-height (vla-add tss \"AXS\"))")))
  (is (equal "ERR" (%activex-print :autocad-2022 "(vla-put-width (vla-add tss \"AXS\") 0.0)")))
  (is (equal "nil" (%activex-print :bricscad-v27 "(vla-put-width (vla-add tss \"AXS\") 0.0)"))))

(test styles-and-layers-are-renamed-with-their-records
  (let ((rename-style "(vla-put-name (vla-add tss \"AXN\") \"AXM\") (list (null (tblsearch \"STYLE\" \"AXN\")) (cdr (assoc 2 (tblsearch \"STYLE\" \"AXM\"))))"))
    ;; the Name of a text style is read-only on AutoCAD
    (is (equal "ERR" (%activex-print :autocad-2022 rename-style)))
    (is (equal "(T \"AXM\")" (%activex-print :bricscad-v27 rename-style))))
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (flet ((is-print (expected source)
             (is (equal expected (%activex-print dialect source)) "~A: ~A" dialect source)))
      ;; the entities of a layer follow it
      (is-print "(T \"AXK\" \"AXK\")"
                "(vla-add (vla-get-layers doc) \"AXL\") (entmake '((0 . \"POINT\") (8 . \"AXL\") (10 0.0 0.0 0.0))) (vla-put-name (vla-item (vla-get-layers doc) \"AXL\") \"AXK\") (list (null (tblsearch \"LAYER\" \"AXL\")) (cdr (assoc 2 (tblsearch \"LAYER\" \"AXK\"))) (cdr (assoc 8 (entget (entlast)))))")
      (is-print "ERR" "(vla-put-name (vla-item (vla-get-layers doc) \"0\") \"AXZ\")")
      (is-print "ERR" "(vla-delete (vla-item tss \"Standard\"))")))
  ;; a style in use is deleted on BricsCAD only
  (let ((delete-used "(setq s (vla-add tss \"AXS\")) (entmake '((0 . \"TEXT\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"x\") (7 . \"AXS\"))) (vla-delete s) (tblsearch \"STYLE\" \"AXS\")"))
    (is (equal "ERR" (%activex-print :autocad-2022 delete-used)))
    (is (equal "nil" (%activex-print :bricscad-v27 delete-used)))))

(test the-linetypes-collection-has-members
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (equal "\"DASHED\""
               (%activex-print dialect "(vla-load (vla-get-linetypes doc) \"DASHED\" \"acad.lin\") (vla-get-name (vla-item (vla-get-linetypes doc) \"dashed\"))")))))

(test collections-and-safearrays-become-lists
  (flet ((is-print (expected source)
           (is (equal expected (%activex-print :bricscad-v27 source)) "~A" source)))
    (dolist (name '("vle-collection->list" "vla-collection->list"))
      (is-print "(\"0\")" (format nil "(mapcar 'vla-get-name (~A (vla-get-layers doc)))" name))
      (is-print "nil" (format nil "(~A (vla-addline ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 0)))" name))
      (is-print "ERR" (format nil "(~A doc 'Layers)" name))
      (is-print "nil" (format nil "(~A \"abc\")" name)))
    (is-print "(1.0 2.0 3.0)" "(vle-safearray->list (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(0 . 2)) '(1.0 2.0 3.0)))")
    (is-print "((1 2) (3 4))" "(vle-safearray->list (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 1) '(0 . 1)) '((1 2) (3 4))))")
    (is-print "ERR" "(vle-safearray->list (vlax-3d-point 1 2 3))")
    (is-print "ERR" "(vle-safearray->list nil)")
    (is-print "((T NIL NIL) (NIL T NIL) (NIL NIL T))"
              "(mapcar '(lambda (f) (mapcar f (list (vlax-make-variant 1) (vlax-make-safearray vlax-vbdouble '(0 . 2)) doc))) '(vle-variantp vle-safearrayp vle-vlaobjectp))")))

(defun %reactor-events (dialect constructor events source)
  "What the reactor of CONSTRUCTOR for EVENTS records while SOURCE runs, printed:
a list of (EVENT ARGUMENT...), a string argument as STR and an object as VLA-OBJECT."
  (string-upcase
   (%activex-print
    dialect
    (format nil "(setq evs nil) (defun cb (r a) (setq evs (cons (cons (vlr-current-reaction-name) (mapcar '(lambda (x) (if (numberp x) x (type x))) a)) evs))) (setq rr (~A nil '(~{(~A . cb)~^ ~}))) ~A (vlr-remove rr) (reverse evs)"
            constructor events source))))

(test undo-gives-its-events
  (let ((events '(":vlr-undosubcommandbegin" ":vlr-undosubcommandend" ":vlr-undosubcommandmark"
                  ":vlr-undosubcommandback" ":vlr-undosubcommandnumber")))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (is (equal "((:VLR-UNDOSUBCOMMANDBEGIN 0) (:VLR-UNDOSUBCOMMANDEND 0) (:VLR-UNDOSUBCOMMANDMARK 0) (:VLR-UNDOSUBCOMMANDBACK 0) (:VLR-UNDOSUBCOMMANDNUMBER 0 1) (:VLR-UNDOSUBCOMMANDNUMBER 0 1))"
                 (%reactor-events dialect "vlr-undo-reactor" events
                                  "(foreach o '(\"_BE\" \"_E\" \"_M\" \"_B\" 1) (command \"_.UNDO\" o)) (command \"_.U\")"))
          "~A" dialect))
    (is (equal "((:VLR-UNDOSUBCOMMANDBEGIN 0) (:VLR-UNDOSUBCOMMANDEND 0))"
               (%reactor-events :autocad-2022 "vlr-undo-reactor" events
                                "(vla-startundomark doc) (vla-endundomark doc)")))
    (is (equal "NIL" (%reactor-events :bricscad-v27 "vlr-undo-reactor" events
                                      "(vla-startundomark doc) (vla-endundomark doc)")))))

(test a-save-gives-beginsave-then-savecomplete
  (uiop:with-temporary-file (:pathname file :type "dxf")
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (dolist (source '("(vla-saveas doc \"~A\")" "(command \"_.SAVE\" \"~A\")"))
        (is (equal "((:VLR-BEGINSAVE VLA-OBJECT STR) (:VLR-SAVECOMPLETE VLA-OBJECT STR))"
                   (%reactor-events dialect "vlr-dwg-reactor" '(":vlr-beginsave" ":vlr-savecomplete")
                                    (format nil source (uiop:native-namestring file))))
            "~A ~A" dialect source)))))

(defparameter +property-objects+
  "(progn (defun mk (d) (entmake d) (entlast))
 (entmake '((0 . \"BLOCK\") (2 . \"PB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (entmake '((0 . \"ENDBLK\")))
 (setq li (mk '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 3.0 4.0 0.0)))
       ci (mk '((0 . \"CIRCLE\") (8 . \"0\") (10 1.0 2.0 0.0) (40 . 2.0)))
       ar (mk '((0 . \"ARC\") (8 . \"0\") (10 1.0 2.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.0)))
       pl (mk '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (43 . 0.0) (10 0.0 0.0) (10 4.0 0.0) (10 4.0 3.0)))
       te (mk '((0 . \"TEXT\") (8 . \"0\") (10 1.0 2.0 0.0) (40 . 2.5) (1 . \"abc\") (50 . 0.5) (41 . 0.8) (51 . 0.1) (7 . \"Standard\")))
       mt (mk '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbMText\") (10 1.0 2.0 0.0) (40 . 2.5) (41 . 20.0) (71 . 1) (1 . \"mtx\") (7 . \"Standard\")))
       in (mk '((0 . \"INSERT\") (8 . \"0\") (2 . \"PB\") (10 1.0 2.0 0.0) (41 . 2.0) (42 . 3.0) (43 . 1.0) (50 . 0.5)))
       po (mk '((0 . \"POINT\") (8 . \"0\") (10 1.0 2.0 0.0)))) nil) "
  "One entity of each measured type.")

(defun %properties-print (dialect names)
  "The value, rounded to four decimals, and the read-only flag of each property of
NAMES, \"VARIABLE NAME\", printed."
  (%activex-print
   dialect
   (format nil "~A (defun rd (x) (cond ((= (type x) 'REAL) (atof (rtos x 2 4))) ((= (type x) 'LIST) (mapcar 'rd x)) (t x))) (mapcar '(lambda (p) (list (rd (getpropertyvalue (eval (car p)) (cadr p))) (ispropertyreadonly (eval (car p)) (cadr p)))) '(~{~A~^ ~}))"
           +property-objects+ names)))

(test object-properties-have-the-measured-values
  (flet ((check (dialect cases)
           (is (equal (format nil "(~{~A~^ ~})" (mapcar #'second cases))
                      (%properties-print dialect (mapcar #'first cases)))
               "~A" dialect)))
    (let ((both '(("(li \"Length\")" "(5.0 ~D)" 1 0) ("(li \"length\")" "(5.0 ~D)" 1 0)
                  ("(li \"StartPoint\")" "((0.0 0.0 0.0) 0)") ("(li \"Color\")" "(\"256\" 0)")
                  ("(li \"Angle\")" "(0.9273 1)") ("(li \"Delta\")" "((3.0 4.0 0.0) ~D)" 1 0)
                  ("(li \"EndParam\")" "(5.0 1)") ("(li \"LineWeight\")" "(-1 0)")
                  ("(li \"Visible\")" "(0 0)") ("(li \"IsPeriodic\")" "(0 1)")
                  ("(ci \"Area\")" "(12.5664 ~D)" 1 0) ("(ci \"Diameter\")" "(4.0 0)")
                  ("(ci \"Circumference\")" "(12.5664 0)") ("(ci \"IsPeriodic\")" "(1 1)")
                  ("(ci \"Normal\")" "((0.0 0.0 1.0) ~D)" 1 0)
                  ("(ar \"Length\")" "(3.0 1)") ("(ar \"Area\")" "(1.005 1)")
                  ("(ar \"StartPoint\")" "((2.7552 2.9589 0.0) 1)")
                  ("(ar \"StartParam\")" "(0.5 1)") ("(ar \"TotalAngle\")" "(1.5 ~D)" 1 0)
                  ("(pl \"Length\")" "(12.0 1)") ("(pl \"Area\")" "(6.0 1)")
                  ("(pl \"Closed\")" "(1 0)") ("(pl \"EndParam\")" "(3.0 1)")
                  ("(pl \"IsOnlyLines\")" "(1 1)") ("(pl \"HasWidth\")" "(0 1)")
                  ("(pl \"IsPeriodic\")" "(1 1)")
                  ("(te \"TextString\")" "(\"abc\" 0)") ("(te \"Oblique\")" "(0.1 0)")
                  ("(te \"WidthFactor\")" "(0.8 0)") ("(te \"AlignmentPoint\")" "((0.0 0.0 0.0) 1)")
                  ("(mt \"Contents\")" "(\"mtx\" 0)") ("(mt \"Width\")" "(20.0 0)")
                  ("(mt \"Location\")" "((1.0 2.0 0.0) 0)")
                  ("(in \"Position\")" "((1.0 2.0 0.0) 0)") ("(in \"Rotation\")" "(0.5 0)")
                  ("(in \"LinetypeScale\")" "(1.0 ~D)" 1 0))))
      (loop for (dialect . column) in '((:autocad-2022 . 0) (:bricscad-v25 . 1) (:bricscad-v27 . 1))
            do (check dialect
                      (loop for (source expected . flags) in both
                            collect (list source (if flags
                                                     (format nil expected (nth column flags))
                                                     expected))))))
    ;; one product's only
    (check :autocad-2022 '(("(li \"StartPoint/X\")" "(0.0 0)") ("(in \"ScaleFactors/Y\")" "(3.0 0)")
                           ("(li \"Handle\")" "(nil 1)") ("(po \"Position/Y\")" "(2.0 0)")))
    (check :bricscad-v27 '(("(pl \"Vertices\")" "(3 1)") ("(te \"Contents\")" "(\"abc\" 0)")
                           ("(mt \"Position\")" "((1.0 2.0 0.0) 0)"))))
  (dolist (case '((:autocad-2022 "(getpropertyvalue li \"Layer\")")
                  (:autocad-2022 "(getpropertyvalue (vlax-ename->vla-object li) \"Length\")")
                  (:autocad-2022 "(getpropertyvalue li \"NoSuch\")")
                  (:bricscad-v27 "(getpropertyvalue li \"NoSuch\")")
                  (:bricscad-v27 "(getpropertyvalue li \"StartPoint/X\")")
                  (:bricscad-v27 "(ispropertyreadonly li \"NoSuch\")")
                  (:bricscad-v27 "(getpropertyvalue li 'Color)")
                  (:bricscad-v27 "(getpropertyvalue nil \"Color\")")
                  (:bricscad-v27 "(listallproperties 'foo)")))
    (is (equal "ERR" (%activex-print (first case)
                                     (concatenate 'string +property-objects+ (second case))))
        "~S" case))
  (flet ((v27 (source) (%activex-print :bricscad-v27 (concatenate 'string +property-objects+ source))))
    (is (equal "5.0" (v27 "(getpropertyvalue (vlax-ename->vla-object li) \"Length\")")))
    (is (equal "(T T)" (v27 "(list (= (getpropertyvalue li \"Layer\") (tblobjname \"LAYER\" \"0\")) (= (getpropertyvalue te \"TextStyle\") (tblobjname \"STYLE\" \"Standard\")))")))
    (is (equal "(\"Length~Native\" NIL)"
               (v27 "(list (ispropertyvalid li \"length\") (ispropertyvalid li \"NoSuch\"))")))
    (is (equal "(\"Angle~Native\" T)"
               (v27 "(setq l (listallproperties li)) (list (car l) (= 'LIST (type (member \"Length~Native\" l))))")))))

(test object-properties-are-set-as-measured
  (flet ((check (dialect object name value codes expected)
           (is (equal expected
                      (%activex-print
                       dialect
                       (format nil "~A (setq r (vl-catch-all-apply 'setpropertyvalue (list ~A ~S ~A))) (cons (if (vl-catch-all-error-p r) 'E r) (vl-remove-if-not '(lambda (p) (member (car p) '~A)) (entget ~A)))"
                               +property-objects+ object name value codes object)))
               "~A ~A ~A ~A" dialect object name value)))
    (loop for (object name value codes autocad bricscad)
            in '(("li" "Color" "\"1\"" "(62 420)" "(nil (62 . 1))" "(T (62 . 1))")
                 ("li" "Color" "\"red\"" "(62 420)" "(nil (62 . 0))" "(T (62 . 0))")
                 ("li" "Color" "\"10,20,30\"" "(62 420)" "(nil (62 . 168) (420 . 660510))" "(T (62 . 168) (420 . 660510))")
                 ("li" "Color" "\"BYLAYER\"" "(62 420)" "(nil (62 . 0))" "(T)")
                 ("li" "Color" "5" "(62 420)" "(nil (62 . 5))" "(T (62 . 0))")
                 ("li" "LayerId" "\"0\"" "(8)" "(E (8 . \"0\"))" "(E (8 . \"0\"))")
                 ("li" "LinetypeScale" "3" "(48)" "(nil (48 . 3.0))" "(T (48 . 3.0))")
                 ("li" "LinetypeScale" "\"4\"" "(48)" "(E)" "(E)")
                 ("li" "StartPoint" "'(1.0 1.0 0.0)" "(10 11)" "(nil (10 1.0 1.0 0.0) (11 3.0 4.0 0.0))" "(T (10 1.0 1.0 0.0) (11 3.0 4.0 0.0))")
                 ("li" "StartPoint/Y" "7.0" "(10)" "(nil (10 0.0 7.0 0.0))" "(E (10 0.0 0.0 0.0))")
                 ("li" "Length" "10.0" "(11)" "(E (11 3.0 4.0 0.0))" "(T (11 6.0 8.0 0.0))")
                 ("li" "Handle" "\"FF\"" "(39)" "(E)" "(E)")
                 ("ci" "Radius" "-1.0" "(40)" "(E (40 . 2.0))" "(T (40 . -1.0))")
                 ("ci" "Diameter" "8.0" "(40)" "(nil (40 . 4.0))" "(T (40 . 4.0))")
                 ("pl" "Closed" "0" "(70)" "(nil (70 . 0))" "(T (70 . 0))")
                 ("te" "TextString" "12" "(1)" "(E (1 . \"abc\"))" "(T (1 . \"12\"))")
                 ("te" "Position" "'(3.0 3.0 0.0)" "(10)" "(nil (10 3.0 3.0 0.0))" "(T (10 3.0 3.0 0.0))")
                 ("mt" "Contents" "\"new\"" "(1)" "(nil (1 . \"new\"))" "(T (1 . \"new\"))")
                 ("in" "ScaleFactors/X" "5.0" "(41 42 43)" "(nil (41 . 5.0) (42 . 3.0) (43 . 1.0))" "(E (41 . 2.0) (42 . 3.0) (43 . 1.0))"))
          do (check :autocad-2022 object name value codes autocad)
             (check :bricscad-v27 object name value codes bricscad))))

(test an-accmcolor-is-made-by-getinterfaceobject
  (flet ((new (dialect progid)
           (%activex-print
            dialect
            (format nil "(setq c (vla-getinterfaceobject (vlax-get-acad-object) ~S)) (setq a (list (vla-get-colormethod c) (vla-get-colorindex c))) (vla-setrgb c 10 20 30) (append a (list (vla-get-red c) (vla-get-green c) (vla-get-blue c) (vla-get-colormethod c) (vla-get-colorindex c)))"
                    progid))))
    (is (equal "(192 256 10 20 30 194 168)" (new :autocad-2022 "AutoCAD.AcCmColor.24")))
    (dolist (progid '("AutoCAD.AcCmColor" "AutoCAD.AcCmColor.23" "AutoCAD.AcCmColor.25"))
      (is (equal "ERR" (new :autocad-2022 progid)))
      (is (equal "(192 256 10 20 30 194 168)" (new :bricscad-v27 progid))))))

(test the-autocad-type-library-is-imported-with-its-prefixes
  (let* ((directory (uiop:ensure-directory-pathname
                     (merge-pathnames (format nil "clal-tlb-~36R/" (random (expt 36 8)))
                                      (uiop:temporary-directory))))
         (library (uiop:native-namestring (merge-pathnames "acax24enu.tlb" directory)))
         (other (uiop:native-namestring (merge-pathnames "other.tlb" directory)))
         (import "(vlax-import-type-library :tlb-filename ~S :methods-prefix \"axm-\" :properties-prefix \"axp-\" :constants-prefix \"axc-\")"))
    (ensure-directories-exist directory)
    (unwind-protect
         (progn
           (dolist (file (list library other))
             (with-open-file (out file :direction :output :if-exists :supersede)
               (write-line "a type library" out)))
           (dolist (dialect '(:autocad-2022 :bricscad-v27))
             (is (equal "(T \"0\" 1 SUBR)"
                        (%activex-print
                         dialect
                         (format nil "(setq r ~@?) (axm-addline ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 0)) (list r (axp-get-layer (vlax-ename->vla-object (entlast))) axc-acred (type axm-addline))"
                                 import library)))
                 "~A" dialect)
             ;; a library whose names are not known is not said to be imported
             (is (equal "nil" (%activex-print dialect (format nil import other)))))
           (is (equal "nil" (%activex-print :bricscad-v27 (format nil import "/no/such/file.tlb"))))
           (is (equal "ERR" (%activex-print :autocad-2022 (format nil import "/no/such/file.tlb")))))
      (uiop:delete-directory-tree directory :validate (constantly t)))))

(test the-insertion-of-a-file-gives-the-insert-events
  (let ((events '(":vlr-begininsert" ":vlr-otherinsert" ":vlr-endinsert")))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (let ((name (uiop:native-namestring file)))
        (dolist (source '("(command \"_.INSERT\" (strcat \"AXF=\" ~S) \"0,0\" 1 1 0)"
                          "(vla-insertblock ms (vlax-3d-point 0 0 0) ~S 1 1 1 0)"))
          (is (equal "((:VLR-BEGININSERT VLA-OBJECT STR VLA-OBJECT) (:VLR-OTHERINSERT VLA-OBJECT VLA-OBJECT) (:VLR-ENDINSERT VLA-OBJECT))"
                     (%reactor-events
                      :bricscad-v27 "vlr-insert-reactor" events
                      (format nil "(entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (vla-saveas doc ~S) ~@?"
                              name source name)))
              "~A" source))))
    ;; a block of the drawing gives none
    (is (equal "NIL" (%reactor-events
                      :bricscad-v27 "vlr-insert-reactor" events
                      "(entmake '((0 . \"BLOCK\") (2 . \"PB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (command \"_.INSERT\" \"PB\" \"0,0\" 1 1 0) (vla-insertblock ms (vlax-3d-point 0 0 0) \"PB\" 1 1 1 0)")))))

(test undo-control-and-auto-give-their-events
  (is (equal "((:VLR-UNDOSUBCOMMANDAUTO 4 NIL) (:VLR-UNDOSUBCOMMANDAUTO 4 SYM) (:VLR-UNDOSUBCOMMANDCONTROL 4 1) (:VLR-UNDOSUBCOMMANDCONTROL 4 2))"
             (%reactor-events :bricscad-v27 "vlr-undo-reactor"
                              '(":vlr-undosubcommandauto" ":vlr-undosubcommandcontrol")
                              "(command \"_.UNDO\" \"_A\" \"_OFF\") (command \"_.UNDO\" \"_A\" \"_ON\") (command \"_.UNDO\" \"_C\" \"_O\") (command \"_.UNDO\" \"_C\" \"_A\")"))))

;;; activex-emulation-2, slice 1: the services of Application and Document. The expected
;;; values are those of probes/sunset/results/activex-step2a-*.txt.

(defparameter +view+ "(defun view () (list (getvar \"VIEWCTR\") (getvar \"VIEWSIZE\"))) (setq acad (vlax-get-acad-object)) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 10.0 10.0 0.0)))")

(defmacro %with-activex-checks ((dialect) &body body)
  `(dolist (,dialect '(:autocad-2022 :bricscad-v27))
     (flet ((is-print (expected source)
              (let ((expected (if (consp expected)
                                  (if (eq ,dialect :autocad-2022) (first expected) (second expected))
                                  expected)))
                (is (string-equal expected (%activex-print ,dialect source))
                    "~A: ~A~% gives ~A" ,dialect source (%activex-print ,dialect source)))))
       ,@body)))

(test the-document-gives-and-sets-system-variables
  (%with-activex-checks (dialect)
    (is-print "((8 \"0\") (2 2) (5 1.0) 8197)"
              "(list (mapcar '(lambda (f) (f (vla-getvariable doc \"CLAYER\"))) (list vlax-variant-type vlax-variant-value)) (mapcar '(lambda (f) (f (vla-getvariable doc \"LUNITS\"))) (list vlax-variant-type vlax-variant-value)) (mapcar '(lambda (f) (f (vla-getvariable doc \"LTSCALE\"))) (list vlax-variant-type vlax-variant-value)) (vlax-variant-type (vla-getvariable doc \"INSBASE\")))")
    (is-print "(0.0 0.0 0.0)" "(vlax-invoke doc 'GetVariable \"INSBASE\")")
    (is-print "(nil 3.0 (1.0 2.0 3.0))"
              "(list (vla-setvariable doc \"LTSCALE\" 3) (getvar \"LTSCALE\") (progn (vla-setvariable doc \"INSBASE\" (vlax-3d-point 1 2 3)) (getvar \"INSBASE\")))")
    ;; what is refused: an error on AutoCAD, nothing on BricsCAD
    (is-print '("ERR" "nil") "(vla-getvariable doc \"NOSUCHVAR\")")
    (is-print '("ERR" "\"0\"") "(vla-setvariable doc \"CLAYER\" \"NOSUCH\") (getvar \"CLAYER\")")
    (is-print '("ERR" "1.0") "(vla-setvariable doc \"LTSCALE\" \"4\") (getvar \"LTSCALE\")")))

(test objects-are-found-by-handle-and-id
  (%with-activex-checks (dialect)
    (is-print "(T T \"AcDbLayerTableRecord\")"
              "(setq li (vla-addline ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0))) (list (equal (vla-handletoobject doc (strcase (vla-get-handle li) t)) li) (equal (vla-objectidtoobject doc (vla-get-objectid li)) li) (vla-get-objectname (vla-handletoobject doc (cdr (assoc 5 (entget (tblobjname \"LAYER\" \"0\")))))))")
    (is-print "ERR" "(vla-handletoobject doc \"FFFFFF\")")
    (is-print "ERR" "(vla-handletoobject doc \"XYZ\")")
    (is-print "(T T T T)"
              "(setq li (vla-addline ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0))) (list (= (vla-get-ownerid li) (vla-get-objectid ms)) (equal (vla-get-document li) doc) (equal (vla-get-application li) (vlax-get-acad-object)) (= (vla-get-count (vla-get-modelspace (vla-get-database li))) (vla-get-count ms)))")
    (is-print "(T nil T)"
              "(mapcar '(lambda (n) (vlax-property-available-p (vla-get-database doc) n)) '(Layers Name Limits))")))

(test the-zoom-methods-set-the-view
  (flet ((source (&rest forms) (apply #'concatenate 'string +view+ (append forms '(" (view)")))))
    (%with-activex-checks (dialect)
      (is-print "((3.0 4.0 0.0) 20.0)" (source "(vla-zoomcenter acad (vlax-3d-point 3 4 0) 20.0)"))
      (is-print "((3.0 4.0 0.0) 10.0)"
                (source "(vla-zoomcenter acad (vlax-3d-point 3 4 0) 20.0) (vla-zoomscaled acad 2.0 acZoomScaledRelative)"))
      ;; absolute: of the limits on AutoCAD, of the view on BricsCAD
      (is-print '("((3.0 4.0 0.0) 50.0)" "((3.0 4.0 0.0) 10.0)")
                (source "(setvar \"LIMMIN\" '(0 0)) (setvar \"LIMMAX\" '(100 100)) (vla-zoomcenter acad (vlax-3d-point 3 4 0) 20.0) (vla-zoomscaled acad 2.0 acZoomScaledAbsolute)"))
      (is-print "((3.0 4.0 0.0) 20.0)"
                (source "(vla-zoomcenter acad (vlax-3d-point 3 4 0) 20.0) (vla-zoomwindow acad (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 0)) (vla-zoomprevious acad)"))
      (is-print "((5.0 5.0 0.0) 10.0)"
                (source "(vla-zoomwindow acad (vlax-3d-point 0 0 0) (vlax-3d-point 10 10 0))")))
    (is (equal "((5.0 5.0 0.0) 10.2)"
               (%activex-print :bricscad-v27
                               (source "(vla-zoomall acad)"))))
    ;; the paper viewport is not in the extents of the model
    (is (equal "(T T)"
               (%activex-print :bricscad-v27
                               "(vla-addline ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0)) (setq a (getvar \"EXTMAX\")) (entget (tblobjname \"LAYER\" \"0\")) (list (equal a (getvar \"EXTMAX\")) (< (car a) 1e10))")))))

(test the-document-has-its-active-objects
  (%with-activex-checks (dialect)
    (is-print "(\"ByLayer\" \"Continuous\")"
              "(setq a (vla-get-name (vla-get-activelinetype doc))) (vla-put-activelinetype doc (vla-item (vla-get-linetypes doc) \"Continuous\")) (list a (getvar \"CELTYPE\"))")
    (is-print "\"AXD\""
              "(vla-put-activedimstyle doc (vla-add (vla-get-dimstyles doc) \"AXD\")) (getvar \"DIMSTYLE\")")
    (is-print "(\"Model\" 1 0 :vlax-false \"Layout1\" 1 \"Model\")"
              "(setq a (list (vla-get-name (vla-get-activelayout doc)) (vla-get-activespace doc))) (vla-put-activespace doc acPaperSpace) (setq a (append a (list (getvar \"TILEMODE\") (vla-get-mspace doc) (vla-get-name (vla-get-activelayout doc))))) (vla-put-activelayout doc (vla-item (vla-get-layouts doc) \"Model\")) (append a (list (getvar \"TILEMODE\") (getvar \"CTAB\")))")
    (is-print '("ERR" ":vlax-true") "(vla-get-mspace doc)")
    (is-print '("ERR" "1") "(vla-put-activespace doc 5) (getvar \"TILEMODE\")")
    (is-print "((1.0 2.0) (30.0 40.0) (1.0 2.0 30.0 40.0))"
              "(vlax-put doc 'Limits '(1.0 2.0 30.0 40.0)) (list (getvar \"LIMMIN\") (getvar \"LIMMAX\") (vlax-get doc 'Limits))")
    (is-print "ERR" "(vlax-put doc 'Limits '(1.0 2.0 30.0))")
    (is-print '("2.5" "0.0") "(vla-put-elevationmodelspace doc 2.5) (getvar \"ELEVATION\")")
    (is-print "(:vlax-false 1)"
              "(setvar \"OSMODE\" 0) (setq a (vla-get-objectsnapmode doc)) (vla-put-objectsnapmode doc :vlax-true) (list a (getvar \"OSMODE\"))")
    (is-print "0" "(vlax-get (vla-getacadstate (vlax-get-acad-object)) 'IsQuiescent)")))

(test purgeall-drops-what-nothing-uses
  (%with-activex-checks (dialect)
    (is-print "(nil nil T T T nil nil T)"
              "(setq ls (vla-get-layers doc)) (foreach n '(\"PU1\" \"PU2\") (vla-add ls n)) (entmake '((0 . \"POINT\") (8 . \"PU2\") (10 0.0 0.0 0.0))) (vla-add tss \"PS1\") (vla-put-activedimstyle doc (vla-add (vla-get-dimstyles doc) \"PD1\")) (vla-add (vla-get-dimstyles doc) \"PD2\") (vla-add (vla-get-blocks doc) (vlax-3d-point 0 0 0) \"PB1\") (setq r (vla-purgeall doc)) (list r (tblsearch \"LAYER\" \"PU1\") (not (null (tblsearch \"LAYER\" \"PU2\"))) (not (null (tblsearch \"STYLE\" \"Standard\"))) (not (null (tblsearch \"DIMSTYLE\" \"PD1\"))) (tblsearch \"DIMSTYLE\" \"PD2\") (tblsearch \"BLOCK\" \"PB1\") (null (tblsearch \"STYLE\" \"PS1\")))")))

(defun %after-sent-input (pieces &optional (setup ""))
  "The value of BEFORE, X and the number of entities, printed, once the PIECES that
SETUP's program sent to the command line have run."
  (reset-autolisp-symbol-table)
  (let ((context nil))
    (run-autolisp-string
     (format nil "(vl-load-com) (setq x nil) ~A (foreach s '(~{~S ~}) (vla-sendcommand (vla-get-activedocument (vlax-get-acad-object)) s)) (setq before x)"
             setup pieces)
     :setup-fn (lambda (c) (setf context c) (%install-cador-and-core c))
     :dialect (%test-dialect :bricscad-v27))
    (clautolisp.autolisp-runtime:run-command-line-input context)
    (string-upcase
     (clautolisp.autolisp-builtins-core:autolisp-value->string
      (clautolisp.autolisp-runtime:autolisp-eval-progn
       (clautolisp.autolisp-runtime:read-runtime-from-string
        "(list before x (if (setq s (ssget \"_X\")) (sslength s) 0))")
       context)
      nil))))

(test sendcommand-runs-when-the-code-has-ended
  (is (equal "(NIL YES 0)" (%after-sent-input '("(setq x 'yes) "))))
  ;; a command and its answers; two spaces end LINE
  (is (equal "(NIL NIL 2)" (%after-sent-input '("_LINE 0,0 1,1 2,2  "))))
  (is (equal "(NIL 1 2)" (%after-sent-input '("_LINE 0,0 1,1 2,2  (setq x 1) "))))
  ;; in pieces, with an expression as an answer
  (is (equal "(NIL NIL 1)" (%after-sent-input '("_CIRCLE 0,0 " "(* 2 3)" " "))))
  ;; no Enter: still on the command line
  (is (equal "(NIL NIL 0)" (%after-sent-input '("(setq x 1)"))))
  ;; a LISP command, then another input
  (is (equal "(NIL 3 0)" (%after-sent-input '("FOO (setq x (1+ x)) ")
                                            "(defun c:foo () (setq x 2) (princ))")))
  ;; an error ends its own input only
  (is (equal "(NIL 2 0)" (%after-sent-input '("(car 1) (setq x 2) ")))))

;;;; A session that is gone is not kept

#+sbcl
(test a-finished-session-is-not-retained
  "What the runtime remembers about a document, a host or a drawing goes away with
it. The stack is scanned conservatively: a few of the sessions may survive."
  (let ((hosts '()))
    (dotimes (i 12)
      (reset-autolisp-symbol-table)
      (run-autolisp-string
       "(vl-load-com) (getvar \"TDINDWG\") (vla-get-name (vla-get-activelayer (vla-get-activedocument (vlax-get-acad-object))))"
       :setup-fn (lambda (context)
                   (push (sb-ext:make-weak-pointer (%install-cador-and-core context)) hosts))
       :dialect (%test-dialect :bricscad-v27)))
    (is (typep (sb-ext:weak-pointer-value (first hosts)) 'clautolisp.cador:cador))
    (sb-ext:gc :full t)
    (is (> 6 (count-if #'sb-ext:weak-pointer-value hosts)))))

;;;; activex-emulation-2, slice 2: the collections of the document
;;;; (probes/sunset/probe-activex-step2b.lsp)

(test dictionaries-and-xrecords
  (%with-activex-checks (dialect)
    (is-print "(\"AcDbDictionary\" \"AXD\" 0 T T)"
              "(setq ds (vla-get-dictionaries doc) d (vla-add ds \"AXD\")) (list (vla-get-objectname d) (vla-get-name d) (vla-get-count d) (equal d (vla-item ds \"axd\")) (equal \"DICTIONARY\" (cdr (assoc 0 (dictsearch (namedobjdict) \"AXD\")))))")
    ;; the data of an XRecord, through ActiveX and through DICTSEARCH
    (is-print "((1 40 70) (8 5 2) ((1 . \"abc\") (40 . 2.5) (70 . 7)))"
              "(setq d (vla-add (vla-get-dictionaries doc) \"AXD\") x (vla-addxrecord d \"R\")) (vla-setxrecorddata x (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 2)) '(1 40 70)) (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant '(0 . 2)) (list \"abc\" 2.5 7))) (vla-getxrecorddata x 'ty 'va) (list (vlax-safearray->list ty) (mapcar 'vlax-variant-type (vlax-safearray->list va)) (cdr (member '(280 . 1) (dictsearch (vlax-vla-object->ename d) \"R\"))))")
    (is-print "(nil nil)"
              "(setq d (vla-add (vla-get-dictionaries doc) \"AXD\") x (vla-addxrecord d \"R\") ty 1 va 1) (vla-getxrecorddata x 'ty 'va) (list ty va)")
    ;; a nested list is refused by BricsCAD
    (is-print '("(10 1.0 2.0 3.0)" "ERR")
              "(setq d (vla-add (vla-get-dictionaries doc) \"AXD\") x (vla-addxrecord d \"R\")) (vlax-invoke x 'SetXRecordData '(10) '((1.0 2.0 3.0))) (assoc 10 (dictsearch (vlax-vla-object->ename d) \"R\"))")
    (is-print "(\"S\" \"T\" 2 (\"R\" \"T\") nil 1 0 nil)"
              "(setq ds (vla-get-dictionaries doc) d (vla-add ds \"AXD\") x (vla-addxrecord d \"R\") s (vla-addobject d \"S\" \"AcDbDictionary\") a (vla-getname d s) l nil) (vla-rename d \"S\" \"T\") (setq b (vla-get-name s) n (vla-get-count d)) (vlax-for o d (setq l (cons (vla-get-name o) l))) (setq e (dictsearch (vlax-vla-object->ename d) \"S\")) (vla-remove d \"T\") (setq m (vla-get-count d)) (vla-delete x) (setq k (vla-get-count d)) (vla-delete d) (list a b n (reverse l) e m k (dictsearch (namedobjdict) \"AXD\"))")
    (dolist (source '("(vla-item (vla-get-dictionaries doc) \"NOPE\")"
                      "(vla-item (vla-get-dictionaries doc) 9999)"
                      "(vla-remove (vla-add (vla-get-dictionaries doc) \"AXD\") \"NOPE\")"
                      "(vla-delete (vla-get-dictionaries doc))"))
      (is-print "ERR" source))))

(defparameter +three-entities+
  "(setq l1 (vla-addline ms (vlax-3d-point 0 0) (vlax-3d-point 1 0)) l2 (vla-addline ms (vlax-3d-point 0 1) (vlax-3d-point 1 1)) c1 (vla-addcircle ms (vlax-3d-point 5 5) 1.0)) ")

(test groups-hold-entities
  (%with-activex-checks (dialect)
    (flet ((is-group (expected source)
             (is-print expected
                       (concatenate 'string +three-entities+
                                    "(setq gs (vla-get-groups doc) g (vla-add gs \"G\")) (vlax-invoke g 'AppendItems (list l1 l2)) "
                                    source))))
      (is-group "(\"AcDbGroup\" 2 T 1)"
                "(list (vla-get-objectname g) (vla-get-count g) (equal l1 (vla-item g 0)) (vla-get-count gs))")
      ;; a property of the group goes to its entities
      (is-group "(1 1 256)" "(vla-put-color g 1) (mapcar 'vla-get-color (list l1 l2 c1))")
      (is-group "(1 \"H\" ERR 0 nil)"
                "(vlax-invoke g 'RemoveItems (list l1)) (setq n (vla-get-count g)) (vla-put-name g \"H\") (setq h (vla-get-name (vla-item gs \"h\")) e (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-item (list gs \"G\"))) 'ERR)) (vla-delete g) (list n h e (vla-get-count gs) (vlax-erased-p l2))")
      ;; an erased entity leaves the group; a group is no drawable entity
      (is-group "(1 2)" "(vla-delete l1) (list (vla-get-count g) (sslength (ssget \"_X\")))")
      (dolist (source '("(vlax-invoke g 'AppendItems (list l1))" "(vla-get-visible g)" "(vla-item g 5)"))
        (is-group "ERR" source)))))

(test applications-ucss-and-views-are-collections
  (%with-activex-checks (dialect)
    (is-print "(\"ACAD\" \"AXA\" nil \"AXB\" nil)"
              "(setq ra (vla-get-registeredapplications doc) r (vla-add ra \"AXA\") a (vla-get-name (vla-item ra \"acad\")) n (vla-get-name r) g (regapp \"AXA\")) (vla-put-name r \"AXB\") (setq b (cdr (assoc 2 (tblsearch \"APPID\" \"AXB\")))) (vla-delete r) (list a n g b (tblsearch \"APPID\" \"AXB\"))")
    (is-print "((1.0 2.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) ((0.0 -1.0 0.0 1.0) (1.0 0.0 0.0 2.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)))"
              "(setq u (vla-add (vla-get-usercoordinatesystems doc) (vlax-3d-point 1 2 0) (vlax-3d-point 1 3 0) (vlax-3d-point 0 2 0) \"U\")) (list (vlax-get u 'Origin) (cdr (assoc 11 (tblsearch \"UCS\" \"U\"))) (vlax-get u 'YVector) (vlax-safearray->list (vlax-variant-value (vla-getucsmatrix u))))")
    (is-print '("ERR" "1")
              "(vla-add (vla-get-usercoordinatesystems doc) (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 1 1 0) \"BAD\") (vla-get-count (vla-get-usercoordinatesystems doc))")
    (is-print '("ERR" "nil") "(vla-get-activeucs doc)")
    ;; on AutoCAD the current UCS follows its record; UCS World leaves it
    (is-print '("(\"U\" (1.0 2.0 0.0) 0 (7.0 8.0 9.0) 1 \"\")" "(\"U\" (1.0 2.0 0.0) 0 (1.0 2.0 0.0) 1 \"\")")
              "(setq u (vla-add (vla-get-usercoordinatesystems doc) (vlax-3d-point 1 2 0) (vlax-3d-point 1 3 0) (vlax-3d-point 0 2 0) \"U\")) (vla-put-activeucs doc u) (setq a (vla-get-name (vla-get-activeucs doc)) o (getvar \"UCSORG\") w (getvar \"WORLDUCS\")) (vla-put-origin u (vlax-3d-point 7 8 9)) (setq p (getvar \"UCSORG\")) (command \"_.UCS\" \"_W\") (list a o w p (getvar \"WORLDUCS\") (getvar \"UCSNAME\"))")
    (is-print "((40 . 20.0) (41 . 30.0) (10 3.0 4.0) nil)"
              "(setq vs (vla-get-views doc) v (vla-add vs \"V\")) (vla-put-height v 20.0) (vla-put-width v 30.0) (vlax-put v 'Center '(3.0 4.0)) (setq r (mapcar '(lambda (c) (assoc c (tblsearch \"VIEW\" \"V\"))) '(40 41 10))) (vla-delete v) (append r (list (tblsearch \"VIEW\" \"V\")))")
    (is-print "(\"*Active\" 1 (1.0 1.0) 1 (11.0 12.0) 25.0 2 1)"
              "(setq ps (vla-get-viewports doc) p (vla-get-activeviewport doc)) (vla-put-gridon p :vlax-true) (vlax-put p 'Center '(11.0 12.0)) (vla-put-height p 25.0) (vla-put-activeviewport doc p) (setq c (getvar \"VIEWCTR\") n (vla-get-count ps)) (vla-add ps \"P\") (setq m (vla-get-count ps)) (vla-deleteconfiguration ps \"P\") (list (vla-get-name p) n (vlax-get p 'UpperRightCorner) (getvar \"GRIDMODE\") (list (car c) (cadr c)) (getvar \"VIEWSIZE\") m (vla-get-count ps))")))

(test selection-sets-select-and-hold-entities
  (%with-activex-checks (dialect)
    (flet ((is-set (expected source)
             (is-print expected
                       (concatenate 'string +three-entities+
                                    "(setq sss (vla-get-selectionsets doc) s (vla-add sss \"S\")) (defun n () (vla-get-count s)) "
                                    source))))
      ;; BricsCAD counts CURRENT and PICKFIRST
      (is-set '("1" "3") "(vla-get-count sss)")
      (is-set '("(\"AcDbCircle\" \"AcDbLine\" \"AcDbLine\")" "(\"AcDbLine\" \"AcDbLine\" \"AcDbCircle\")")
              "(vla-select s acselectionsetall) (vlax-for o s (setq l (cons (vla-get-objectname o) l))) (reverse l)")
      (is-set "(2 2 3 0)"
              "(vla-select s acselectionsetall (vlax-3d-point 0 0) (vlax-3d-point 1 1) (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 0)) '(0)) (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant '(0 . 0)) '(\"LINE\"))) (setq a (n)) (vlax-invoke s 'AddItems (list l1)) (setq b (n)) (vla-select s acselectionsetall) (setq c (n)) (vla-clear s) (list a b c (n))")
      (is-set "(2 3 1 1 2 1 1)"
              "(defun try (m a) (vla-clear s) (vlax-invoke-method s 'Select m (vlax-3d-point (car a)) (vlax-3d-point (cadr a))) (n)) (defun poly (m p) (vla-clear s) (vlax-invoke s 'SelectByPolygon m p) (n)) (list (try 0 '((-1 -1 0) (2 2 0))) (try 1 '((0.5 -1 0) (5 5 0))) (poly 6 '(3.0 3.0 0.0 7.0 3.0 0.0 7.0 7.0 0.0 3.0 7.0 0.0)) (poly 7 '(5.5 5.5 0.0 9.0 5.5 0.0 9.0 9.0 0.0)) (poly 2 '(0.5 -1.0 0.0 0.5 2.0 0.0)) (progn (vla-clear s) (vla-zoomcenter (vlax-get-acad-object) (vlax-3d-point 0 0) 20.0) (vla-selectatpoint s (vlax-3d-point 0.5 0)) (n)) (progn (vla-clear s) (vla-select s acselectionsetlast) (n)))")
      (is-set '("ERR" "2") "(vlax-invoke s 'AddItems (list l1 l2)) (vlax-invoke s 'RemoveItems (list c1)) (n)")
      (is-set "(T 0 nil)"
              "(vlax-invoke s 'AddItems (list c1)) (vla-erase s) (list (vlax-erased-p c1) (n) (vlax-erased-p l1))")
      ;; the case of the name; plain lists as a filter
      (is-set '("ERR" "\"S\"") "(vla-get-name (vla-item sss \"s\"))")
      (is-set '("ERR" "0") "(vlax-invoke s 'Select acselectionsetall nil nil '(0) '(\"LINE\")) (n)")
      (is-set "(\"CURRENT\" 2 \"PICKFIRST\" 2)"
              "(ssget \"_X\" '((0 . \"LINE\"))) (vla-select s acselectionsetlast) (setq c (vla-get-activeselectionset doc) p (vla-get-pickfirstselectionset doc)) (vla-delete s) (list (vla-get-name c) (vla-get-count c) (vla-get-name p) (vla-get-count sss))")
      (dolist (source '("(vla-add sss \"S\")" "(vla-item s 3)" "(vla-item sss \"NOPE\")"
                        "(vla-get-objectname s)" "(vla-select s 99)"))
        (is-set "ERR" source)))))

(test summary-info-keeps-the-properties-of-the-drawing
  (%with-activex-checks (dialect)
    (is-print "(\"\" \"t\" \"t\")"
              "(setq si (vla-get-summaryinfo doc) a (vla-get-title si)) (vla-put-title si \"t\") (list a (vla-get-title si) (vla-get-title (vla-get-summaryinfo doc)))")
    (is-print "(2 (\"K1\" \"V1\") \"W\" (\"K9\" \"V9\") 0)"
              "(setq si (vla-get-summaryinfo doc)) (vla-addcustominfo si \"K1\" \"V1\") (vla-addcustominfo si \"K2\" \"V2\") (setq n (vla-numcustominfo si)) (vla-getcustombyindex si 0 'k 'v) (setq a (list k v)) (vla-setcustombykey si \"K2\" \"W\") (vla-getcustombykey si \"K2\" 'w) (vla-setcustombyindex si 0 \"K9\" \"V9\") (vla-getcustombyindex si 0 'k 'v) (vla-removecustombykey si \"K2\") (vla-removecustombyindex si 0) (list n a w (list k v) (vla-numcustominfo si))")
    ;; a key twice, and a key that is not there
    (is-print '("ERR" "2")
              "(setq si (vla-get-summaryinfo doc)) (vla-addcustominfo si \"K\" \"1\") (vla-addcustominfo si \"K\" \"2\") (vla-numcustominfo si)")
    (is-print '("ERR" "nil") "(vla-removecustombykey (vla-get-summaryinfo doc) \"NOPE\")")
    (is-print "ERR" "(vla-getcustombykey (vla-get-summaryinfo doc) \"NOPE\" 'v)")))

(test a-property-is-available-to-be-changed
  (%with-activex-checks (dialect)
    (is-print "(T T T nil nil)"
              "(setq l (vla-addline ms (vlax-3d-point 0 0) (vlax-3d-point 1 0))) (list (vlax-property-available-p l 'Layer) (vlax-property-available-p l 'Layer T) (vlax-property-available-p l 'Handle) (vlax-property-available-p l 'Handle T) (vlax-property-available-p l 'Nope T))")
    (is-print "\"#<variant 8 abc> #<variant 2 7> #<variant 5 2.5> #<variant 8197 ...>\""
              "(strcat (vl-princ-to-string (vlax-make-variant \"abc\")) \" \" (vl-princ-to-string (vlax-make-variant 7 vlax-vbinteger)) \" \" (vl-princ-to-string (vlax-make-variant 2.5)) \" \" (vl-princ-to-string (vlax-3d-point 1 2 3)))")))

;;;; activex-emulation-2, slice 3: Utility (probes/sunset/probe-activex-step2c.lsp)

(test utility-converts-and-computes
  (%with-activex-checks (dialect)
    (flet ((is-utility (expected source)
             (is-print expected (concatenate 'string "(setq u (vla-get-utility doc)) " source))))
      (is-utility '("((1.0 12.0 3.0) 0.785398 5.49779 0.0)" "((1.0 12.0 3.0) 0.785398163397448 5.49778714378214 0.0)")
                  "(list (vlax-invoke u 'PolarPoint '(1.0 2.0 3.0) (/ pi 2) 10.0) (vla-anglefromxaxis u (vlax-3d-point 0 0 0) (vlax-3d-point 1 1 5)) (vla-anglefromxaxis u (vlax-3d-point 0 0 0) (vlax-3d-point 1 -1 0)) (vla-anglefromxaxis u (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0)))")
      (is-utility '("(0.785398 0.794125 0.785398 1.5 0.785398 0.698132 5.49779)" "(0.785398163397448 0.79412480965742 0.785398163397448 1.5 0.785398163397448 0.698131700797732 5.49778714378214)")
                  "(mapcar '(lambda (s m) (vla-angletoreal u s m)) '(\"45\" \"45d30'\" \"50g\" \"1.5r\" \"N45dE\" \"400\" \"-45\") '(0 1 2 3 1 0 0))")
      (is-utility "(\"45.0000\" \"45d0'0\\\"\" \"50.000g\" \"0.785r\" \"57.30\")"
                  "(setvar \"DIMZIN\" 0) (list (vla-angletostring u 0.785398 0 4) (vla-angletostring u 0.785398 1 4) (vla-angletostring u 0.785398 2 3) (vla-angletostring u 0.785398 3 3) (vla-angletostring u 1 0 2))")
      (is-utility "(17.5 17.5 17.5 17.5 17.5 17.5)"
                  "(mapcar '(lambda (s m) (vla-distancetoreal u s m)) '(\"17.5\" \"1.75E+01\" \"1'-5.5\\\"\" \"1'-5 1/2\\\"\" \"17 1/2\" \"17.5\") '(2 1 3 4 5 -1))")
      (is-utility "(\"1.750E+01\" \"17.500\" \"1'-5.500\\\"\" \"1'-5 1/2\\\"\" \"17 1/2\" \"17.500\")"
                  "(setvar \"DIMZIN\" 0) (mapcar '(lambda (m) (vla-realtostring u 17.5 m 3)) '(1 2 3 4 5 -1))")
      ;; a unit there is not
      (is-utility '("ERR" "(0.785398163397448 \"N 45d0'0\\\" E\" 17.5 \"17 1/2\")")
                  "(list (vla-angletoreal u \"45\" 99) (vla-angletostring u 0.785398 99 3) (vla-distancetoreal u \"17.5\" 99) (vla-realtostring u 17.5 99 3))")
      (is-utility "((-2.0 0.0 0.0) (1.0 3.0 0.0) (0.0 1.0 0.0) (3.0 1.0 2.0) (2.0 3.0 1.0))"
                  "(vla-put-activeucs doc (vla-add (vla-get-usercoordinatesystems doc) (vlax-3d-point 1 2 0) (vlax-3d-point 1 3 0) (vlax-3d-point 0 2 0) \"U\")) (list (vlax-invoke u 'TranslateCoordinates '(1.0 0.0 0.0) 0 1 0) (vlax-invoke u 'TranslateCoordinates '(1.0 0.0 0.0) 1 0 0) (vlax-invoke u 'TranslateCoordinates '(1.0 0.0 0.0) 1 0 -1) (vlax-invoke u 'TranslateCoordinates '(1.0 2.0 3.0) 4 0 0 '(1.0 0.0 0.0)) (vlax-invoke u 'TranslateCoordinates '(1.0 2.0 3.0) 0 4 0 '(1.0 0.0 0.0)))")
      (is-utility "(nil (1.0 2.0 3.0) 5 (1 2) 2)"
                  "(setq r (vla-createtypedarray u 'a vlax-vbdouble 1.0 2.0 3.0)) (vlax-invoke-method u 'CreateTypedArray 'b vlax-vbinteger 1 2) (list r (vlax-safearray->list a) (vlax-safearray-type a) (vlax-safearray->list b) (vlax-safearray-type b))")
      (is-utility "(:VLAX-TRUE :VLAX-FALSE T nil T)"
                  "(list (vla-isurl u \"http://www.example.com\") (vla-isurl u \"c:/a.dwg\") (vlax-method-applicable-p u 'GetPoint) (vlax-method-applicable-p u 'Nope) (= (vla-getobjectidstring u ms 0) (itoa (vla-get-objectid ms))))")
      (dolist (source '("(vla-angletoreal u \"abc\" 0)" "(vla-angletoreal u \"\" 0)"
                        "(vla-distancetoreal u \"abc\" 2)" "(vla-realtostring u \"x\" 2 3)"
                        "(vlax-invoke u 'TranslateCoordinates '(1.0 2.0 3.0) 4 0 0)"
                        "(vlax-invoke u 'TranslateCoordinates '(1.0 2.0 3.0) 99 0 0)"
                        "(vlax-get u 'ObjectName)"))
        (is-utility "ERR" source)))))

(test utility-asks-the-user
  (flet ((answer (source input)
           (reset-autolisp-symbol-table)
           (autolisp-string-value
            (%get-with-mock-input
             (format nil "(progn (vl-load-com) (setq doc (vla-get-activedocument (vlax-get-acad-object)) u (vla-get-utility doc)) (setq r (vl-catch-all-apply '(lambda () ~A))) (vl-prin1-to-string (if (vl-catch-all-error-p r) 'ERR r)))" source)
             input))))
    (is (string= "(1.0 2.0 0.0)" (answer "(vlax-invoke u 'GetPoint nil \"p? \")" "1.0,2.0")))
    (is (string= "42" (answer "(vla-getinteger u \"n? \")" "42")))
    (is (string= "3.5" (answer "(vla-getreal u \"r? \")" "3.5")))
    (is (string= "\"Yes\"" (answer "(progn (vla-initializeuserinput u 1 \"Yes No\") (vla-getkeyword u \"yn? \"))" "Yes")))
    (is (string= "\"a b\"" (answer "(vla-getstring u :vlax-true \"s? \")" "a b")))
    (is (string= "\"a\"" (answer "(vla-getstring u :vlax-false \"s? \")" "a b")))
    ;; the object and the point go to the two quoted symbols
    (is (string= "(nil \"AcDbCircle\" (1.0 0.0 0.0))"
                 (answer "(progn (vla-addcircle (vla-get-modelspace doc) (vlax-3d-point 0 0) 1.0) (setq n (vla-getentity u 'o 'p \"e? \")) (list n (vla-get-objectname o) (vlax-safearray->list (vlax-variant-value p))))" "1.0,0.0")))
    ;; nothing there
    (is (string= "ERR" (answer "(vla-getentity u 'o 'p \"e? \")" "1.0,0.0")))))

;;;; activex-emulation-2, slice 4: the Add... methods that make entities
;;;; (probes/sunset/probe-activex-step2d.lsp, step2e, step2f)

(defparameter +creation-helpers+
  ;; the groups of an object, points and objects as variants, what is in the block of a
  ;; dimension; the dimension variables of a metric drawing
  (concatenate 'string
   "(defun g (ks o / e) (setq e (entget (vlax-vla-object->ename o))) (mapcar '(lambda (k) (cdr (assoc k e))) ks)) "
   "(defun pts (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l))) "
   "(defun objs (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length l)))) l))) "
   "(defun blk (d / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" (cdr (assoc 2 (entget (vlax-vla-object->ename d)))))))) (while e (setq r (cons (cdr (assoc 0 (entget e))) r) e (entnext e))) (reverse r)) "
   "(foreach v '((\"DIMTXT\" 2.5) (\"DIMASZ\" 2.5) (\"DIMGAP\" 0.625) (\"DIMTAD\" 1) (\"DIMTIH\" 0) (\"DIMTOH\" 0) (\"DIMTOFL\" 1) (\"DIMATFIT\" 3) (\"DIMEXE\" 1.25) (\"DIMEXO\" 0.625) (\"DIMDEC\" 2) (\"DIMZIN\" 8) (\"MEASUREMENT\" 1)) (setvar (car v) (cadr v))) "))

(test simple-entities-are-made-through-activex
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "(\"TEXT\" (1.0 2.0 3.0) 2.5 \"abc\" \"Standard\" 0 0)"
               "(g '(0 10 40 1 7 72 73) (vla-addtext ms \"abc\" (vlax-3d-point 1 2 3) 2.5))")
      (is-made "((1.0 2.0 0.0) 10.0 \"abc\\\\Pdef\" 1 1)"
               "(g '(10 41 1 71 73) (vla-addmtext ms (vlax-3d-point 1 2 0) 10.0 \"abc\\\\Pdef\"))")
      (is-made "((\"POINT\" (1.0 2.0 3.0)) ((0.0 0.0 0.0) (0.6 0.8 0.0)) ((0.0 0.0 0.0) (0.6 0.8 0.0)))"
               "(list (g '(0 10) (vla-addpoint ms (vlax-3d-point 1 2 3))) (g '(10 11) (vla-addray ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0))) (g '(10 11) (vla-addxline ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0))))")
      (is-made "(\"AcDb2dPolyline\" (\"POLYLINE\" 1 0) 9 (4.0 0.0 0.0))"
               "(setq p (vla-addpolyline ms (pts '(0.0 0.0 0.0 4.0 0.0 0.0 4.0 3.0 0.0)))) (list (vla-get-objectname p) (g '(0 66 70) p) (length (vlax-get p 'Coordinates)) (cdr (assoc 10 (entget (entnext (entnext (vlax-vla-object->ename p)))))))")
      (is-made "(\"AcDb3dPolyline\" (\"POLYLINE\" 1 8) 32)"
               "(setq p (vla-add3dpoly ms (pts '(0.0 0.0 0.0 4.0 0.0 1.0 4.0 3.0 2.0)))) (list (vla-get-objectname p) (g '(0 66 70) p) (cdr (assoc 70 (entget (entnext (vlax-vla-object->ename p))))))")
      (is-made "(\"ELLIPSE\" (1.0 2.0 3.0) (4.0 0.0 0.0) 0.5 0.0)"
               "(g '(0 10 11 40 41) (vla-addellipse ms (vlax-3d-point 1 2 3) (vlax-3d-point 4 0 0) 0.5))")
      (is-made '("(\"SPLINE\" 1064 3 9 5 3 (1.0 0.0 0.0) (1.0 0.0 0.0))"
                   "(\"SPLINE\" 1064 3 9 5 3 (1.0 0.0 0.0) (0.0 0.0 0.0))")
               "(g '(0 70 71 72 73 74 12 13) (vla-addspline ms (pts '(0.0 0.0 0.0 4.0 3.0 0.0 8.0 0.0 0.0)) (vlax-3d-point 1 0 0) (vlax-3d-point 1 0 0)))")
      (is-made "(\"SOLID\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) (1.0 1.0 0.0))"
               "(g '(0 10 11 12 13) (vla-addsolid ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 0 1 0) (vlax-3d-point 1 1 0)))")
      (is-made "(\"TRACE\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) (1.0 1.0 0.0))"
               "(g '(0 10 11 12 13) (vla-addtrace ms (pts '(0.0 0.0 0.0 1.0 0.0 0.0 0.0 1.0 0.0 1.0 1.0 0.0))))")
      (is-made "(\"3DFACE\" (0.0 0.0 0.0) (1.0 0.0 0.0) (1.0 1.0 1.0) (0.0 1.0 2.0) 0)"
               "(g '(0 10 11 12 13 70) (vla-add3dface ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 1 1 1) (vlax-3d-point 0 1 2)))")
      (is-made "(\"AcDbMInsertBlock\" (\"INSERT\" \"AXB\" 1.0 2.0 0.5 3 2 20.0 10.0))"
               "(vla-addline (vla-add (vla-get-blocks doc) (vlax-3d-point 0 0 0) \"AXB\") (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (setq m (vla-addminsertblock ms (vlax-3d-point 1 2 0) \"AXB\" 1.0 2.0 1.0 0.5 2 3 10.0 20.0)) (list (vla-get-objectname m) (g '(0 2 41 42 50 70 71 44 45) m))")
      (is-made '("ERR"
                   "(0 0)")
               "(vla-addline (vla-add (vla-get-blocks doc) (vlax-3d-point 0 0 0) \"AXB\") (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (g '(70 71) (vla-addminsertblock ms (vlax-3d-point 1 2 0) \"AXB\" 1.0 1.0 1.0 0.0 0 0 10.0 20.0))"))))

(test hatches-and-leaders-are-made-through-activex
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "(0 2 (\"SOLID\" 1 1 2) (1 4 1 0 1 1))"
               "(setq c (vla-addcircle ms (vlax-3d-point 5 5 0) 2.0) r (vla-addlightweightpolyline ms (pts '(0.0 0.0 10.0 0.0 10.0 10.0 0.0 10.0))) h (vla-addhatch ms achatchpatterntypepredefined \"SOLID\" :vlax-true)) (vla-put-closed r :vlax-true) (setq n0 (vla-get-numberofloops h)) (vla-appendouterloop h (objs (list r))) (vla-appendinnerloop h (objs (list c))) (vla-evaluate h) (list n0 (vla-get-numberofloops h) (g '(2 70 71 91) h) (mapcar 'cdr (vl-remove-if-not '(lambda (x) (member (car x) '(92 93 97))) (entget (vlax-vla-object->ename h)))))")
      (is-made '("(\"ANSI31\" 0 0 1 1 0.785398 -2.24506 2.24506)"
                   "(\"ANSI31\" 0 0 1 1 0.785398163397448 -2.24506399654981 2.24506399654981)")
               "(g '(2 70 71 76 78 53 45 46) (vla-addhatch ms achatchpatterntypepredefined \"ANSI31\" :vlax-false))")
      (is-made "(\"AcDbLeader\" (1 0 0 4) T)"
               "(setq a (vla-addmtext ms (vlax-3d-point 4 2 0) 5.0 \"abc\") l (vla-addleader ms (pts '(0.0 0.0 0.0 2.0 2.0 0.0 4.0 2.0 0.0)) a aclinewitharrow)) (list (vla-get-objectname l) (g '(71 72 73 76) l) (eq (cdr (assoc 340 (entget (vlax-vla-object->ename l)))) (vlax-vla-object->ename a)))"))))

(test dimensions-are-made-through-activex
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "(\"AcDbAlignedDimension\" (\"DIMENSION\" \"*D1\" (1.56 5.08 0.0) (0.0 0.0 0.0) (3.0 4.0 0.0) 5.0 33) (\"LINE\" \"LINE\" \"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"MTEXT\" \"POINT\" \"POINT\" \"POINT\"))"
               "(setq d (vla-adddimaligned ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 3 0))) (list (vla-get-objectname d) (g '(0 2 10 13 14 42 70) d) (blk d))")
      (is-made "(\"AcDbRotatedDimension\" (\"*D1\" (3.0 6.0 0.0) (0.0 0.0 0.0) (3.0 4.0 0.0) 3.0 0.0 32))"
               "(setq d (vla-adddimrotated ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 6 0) 0.0)) (list (vla-get-objectname d) (g '(2 10 13 14 42 50 70) d))")
      (is-made '("(\"AcDbRadialDimension\" ((0.0 0.0 0.0) (6.07299 11.2578 0.0) (3.0 4.0 0.0) 5.0 36))"
                   "(\"AcDbRadialDimension\" ((0.0 0.0 0.0) (7.59004089608789 10.1200545281172 0.0) (3.0 4.0 0.0) 5.0 164))")
               "(setq d (vla-adddimradial ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) 2.0)) (list (vla-get-objectname d) (g '(10 11 15 42 70) d))")
      (is-made "(\"AcDbDiametricDimension\" ((-3.0 -4.0 0.0) (3.0 4.0 0.0) 10.0 163))"
               "(setq d (vla-adddimdiametric ms (vlax-3d-point 3 4 0) (vlax-3d-point -3 -4 0) 2.0)) (list (vla-get-objectname d) (g '(10 15 42 70) d))")
      (is-made "(\"AcDbOrdinateDimension\" ((0.0 0.0 0.0) (3.0 4.0 0.0) (5.0 10.0 0.0) 3.0 102))"
               "(setq d (vla-adddimordinate ms (vlax-3d-point 3 4 0) (vlax-3d-point 5 10 0) :vlax-true)) (list (vla-get-objectname d) (g '(10 13 14 42 70) d))")
      (is-made '("(\"AcDb2LineAngularDimension\" (1.5708 34))"
                   "(\"AcDb2LineAngularDimension\" (1.5707963267949 34))")
               "(setq d (vla-adddimangular ms (vlax-3d-point 0 0 0) (vlax-3d-point 40 0 0) (vlax-3d-point 0 40 0) (vlax-3d-point 30 30 0))) (list (vla-get-objectname d) (g '(42 70) d))")
      (is-made '("(\"AcDb3PointAngularDimension\" ((40.0 0.0 0.0) (0.0 40.0 0.0) (0.0 0.0 0.0) 1.5708 37))"
                   "(\"AcDb3PointAngularDimension\" ((40.0 0.0 0.0) (0.0 40.0 0.0) (0.0 0.0 0.0) 1.5707963267949 37))")
               "(setq d (vla-adddim3pointangular ms (vlax-3d-point 0 0 0) (vlax-3d-point 40 0 0) (vlax-3d-point 0 40 0) (vlax-3d-point 30 30 0))) (list (vla-get-objectname d) (g '(13 14 15 42 70) d))")
      (is-made '("(\"AcDbArcDimension\" (\"ARC_DIMENSION\" 15.708 37))"
                   "(\"AcDbArcDimension\" (\"ARC_DIMENSION\" 15.707963267949 40))")
               "(setq d (vla-adddimarc ms (vlax-3d-point 0 0 0) (vlax-3d-point 10 0 0) (vlax-3d-point 0 10 0) (vlax-3d-point 10 10 0))) (list (vla-get-objectname d) (g '(0 42 70) d))")
      (is-made "(\"*D2\")"
               "(vla-adddimaligned ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 3 0)) (g '(2) (vla-adddimaligned ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 3 0)))"))))

(test made-entities-are-in-their-space-and-notified
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "(NOPE)"
               "(vl-remove-if '(lambda (n) (vlax-method-applicable-p ms n)) '(AddText AddMText AddPoint AddPolyline Add3DPoly AddRay AddXline AddEllipse AddSpline AddSolid AddTrace Add3DFace AddShape AddMInsertBlock AddHatch AddLeader AddDimAligned AddDimRotated AddDimRadial AddDimDiametric AddDimOrdinate AddDimAngular AddDim3PointAngular AddDimArc AddDimRadialLarge AddMLine Nope))")
      (is-made "(\"TEXT\" \"POINT\")"
               "(setq got nil) (defun cb (r l) (setq got (cons (cdr (assoc 0 (entget (cadr l)))) got))) (vlr-acdb-reactor nil '((:vlr-objectappended . cb))) (vla-addtext ms \"abc\" (vlax-3d-point 1 2 3) 2.5) (vla-addpoint ms (vlax-3d-point 1 2 3)) (reverse got)")
      (is-made "(\"POINT\" 1 \"Layout1\")"
               "(g '(0 67 410) (vla-addpoint (vla-get-paperspace doc) (vlax-3d-point 1 2 3)))")
      (is-made "(0 1)"
               "(progn (vla-addpoint (vla-get-paperspace doc) (vlax-3d-point 1 2 3)) (list (vla-get-count ms) (vla-get-count (vla-get-paperspace doc))))"))))

(test what-cannot-be-made-is-refused
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "ERR"
               "(vla-addtext ms \"abc\" (vlax-3d-point 1 2 0) 0.0)")
      (is-made "ERR"
               "(vla-addpolyline ms (pts '(0.0 0.0 0.0)))")
      (is-made "ERR"
               "(vla-add3dpoly ms (pts '(0.0 0.0 0.0 1.0)))")
      (is-made "ERR"
               "(vla-addtext ms \"abc\" \"x\" 1.0)")
      (is-made "ERR"
               "(vla-addtext ms \"abc\")")
      (is-made "ERR"
               "(vla-addhatch ms achatchpatterntypepredefined \"NOPE\" :vlax-false)")
      (is-made "ERR"
               "(vla-addminsertblock ms (vlax-3d-point 1 2 0) \"NOPE\" 1.0 2.0 1.0 0.5 2 3 10.0 20.0)")
      (is-made "ERR"
               "(vla-addleader ms (pts '(0.0 0.0 0.0 2.0 2.0 0.0)) nil aclinewitharrow)")
      (is-made '("ERR"
                   "(\"RAY\" (1.0 1.0 0.0) (0.0 0.0 0.0))")
               "(g '(0 10 11) (vla-addray ms (vlax-3d-point 1 1 0) (vlax-3d-point 1 1 0)))")
      (is-made '("ERR"
                   "(\"XLINE\" (1.0 1.0 0.0) (0.0 0.0 0.0))")
               "(g '(0 10 11) (vla-addxline ms (vlax-3d-point 1 1 0) (vlax-3d-point 1 1 0)))")
      (is-made '("ERR"
                   "(\"CIRCLE\" 0.0)")
               "(g '(0 40) (vla-addcircle ms (vlax-3d-point 1 1 0) 0.0))")
      (is-made '("ERR"
                   "(\"LEADER\" 1)")
               "(setq a (vla-addmtext ms (vlax-3d-point 4 2 0) 5.0 \"abc\")) (g '(0 76) (vla-addleader ms (pts '(0.0 0.0 0.0)) a aclinewitharrow))"))))

(test made-entities-are-saved-and-read-again
  (let* ((file (namestring (merge-pathnames (format nil "made-~D.dxf" (random 1000000))
                                            (uiop:temporary-directory))))
         (source (format nil "(vla-addline (vla-add (vla-get-blocks doc) (vlax-3d-point 0 0 0) \"AXB\") (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (setq d (vla-adddimaligned ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 3 0)) m (vla-addminsertblock ms (vlax-3d-point 1 2 0) \"AXB\" 1.0 2.0 1.0 0.5 2 3 10.0 20.0) p (vla-add3dpoly ms (pts '(0.0 0.0 0.0 4.0 0.0 1.0 4.0 3.0 2.0))) s (vla-addspline ms (pts '(0.0 0.0 0.0 4.0 3.0 0.0 8.0 0.0 0.0)) (vlax-3d-point 1 0 0) (vlax-3d-point 1 0 0)) h (vla-addhatch ms achatchpatterntypepredefined \"SOLID\" :vlax-true)) (vla-appendouterloop h (objs (list (vla-addcircle ms (vlax-3d-point 5 5 0) 2.0)))) (vla-evaluate h) (vla-saveas doc ~S) (setq new (vla-open (vla-get-documents (vlax-get-acad-object)) ~:*~S) names nil) (vlax-for o (vla-get-modelspace new) (setq names (cons (vla-get-objectname o) names))) (vlax-for b (vla-get-blocks new) (if (= (vla-get-name b) \"*D1\") (setq names (cons (vla-get-count b) names)))) (reverse names)" file)))
    (unwind-protect
         (is (string= "(\"AcDbAlignedDimension\" \"AcDbMInsertBlock\" \"AcDb3dPolyline\" \"AcDbSpline\" \"AcDbHatch\" \"AcDbCircle\" 11)"
                      (%activex-print :autocad-2022 (concatenate 'string +creation-helpers+ source))))
      (uiop:delete-file-if-exists file))))

;;;; The methods of the entities (activex-emulation-2, slice 5)

(test entities-are-mirrored-turned-and-scaled-through-activex
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "(((1.0 1.0 0.0) (4.0 1.0 0.0)) ((-1.0 1.0 0.0) (-4.0 1.0 0.0)) 2)"
               "(setq o (vla-addline ms (vlax-3d-point 1 1 0) (vlax-3d-point 4 1 0)) m (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0))) (list (g '(10 11) o) (g '(10 11) m) (vla-get-count ms))")
      (is-made '("(((1.0 -2.0 0.0) 2.0 4.78319 5.78319 (0.0 0.0 1.0)) ((-1.0 2.0 0.0) 1.64159 2.64159 (0.0 0.0 -1.0)))"
                 "(((1.0 -2.0 0.0) 2.0 4.78318530717959 5.78318530717959 (0.0 0.0 1.0)) ((-1.0 2.0 0.0) 1.64159265358979 2.64159265358979 (0.0 0.0 -1.0)))")
               "(setq o (vla-addarc ms (vlax-3d-point 1 2 0) 2.0 0.5 1.5)) (list (g '(10 40 50 51 210) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))) (g '(10 50 51 210) (vla-mirror3d o (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 0 1 0))))")
      (is-made '("(nil ((1.0 2.0 -1.22465e-16) 2.0 (0.0 -1.0 0.0)))"
                 "(NIL ((1.0 2.0 0.0) 2.0 (0.0 -1.0 0.0)))")
               "(setq o (vla-addcircle ms (vlax-3d-point 1 2 0) 2.0)) (list (vla-rotate3d o (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (/ pi 2)) (g '(10 40 210) o))")
      (is-made '("(nil ((1.0 4.0 0.0) (8.0 0.0 0.0) 0.5))"
                 "(NIL ((1.0 4.0 0.0) (8.0 0.0 0.0) 0.5))")
               "(setq o (vla-addellipse ms (vlax-3d-point 1 2 0) (vlax-3d-point 4 0 0) 0.5)) (list (vla-scaleentity o (vlax-3d-point 1 0 0) 2.0) (g '(10 11 40) o))")
      (is-made "((38 . 7.0) (10 5.0 6.0) (42 . 0.5) (10 5.0 14.0) (42 . 0.0) (10 -1.0 14.0) (42 . 0.0))"
               "(setq o (vla-addlightweightpolyline ms (pts '(0.0 0.0 4.0 0.0 4.0 3.0)))) (vla-setbulge o 0 0.5) (vla-transformby o (vlax-tmatrix '((0.0 -2.0 0.0 5.0) (2.0 0.0 0.0 6.0) (0.0 0.0 2.0 7.0) (0.0 0.0 0.0 1.0)))) (vl-remove-if-not '(lambda (x) (member (car x) '(10 38 42))) (entget (vlax-vla-object->ename o)))")
      (is-made '("((-5.57981 2.0 0.0) 0.0 0)"
                 "((-5.37789896130562 2.0 0.0) 0.0 0)")
               "(setq o (vla-addtext ms \"abc\" (vlax-3d-point 1 2 0) 2.0)) (g '(10 50 71) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0)))")
      (is-made '("(((-1.0 2.0 0.0) 0.0 2) ((1.0 -2.0 0.0) 3.14159 2))"
                 "(((-1.0 2.0 0.0) 0.0 2) ((1.0 -2.0 0.0) 3.14159265358979 2))")
               "(setvar \"MIRRTEXT\" 1) (setq o (vla-addtext ms \"abc\" (vlax-3d-point 1 2 0) 2.0)) (list (g '(10 50 71) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0))) (g '(10 50 71) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))))")
      (is-made "((-1.0 2.0 0.0) (1.0 0.0 0.0) 3)"
               "(setq o (vla-addmtext ms (vlax-3d-point 1 2 0) 10.0 \"abc\")) (g '(10 11 71) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0)))")
      (is-made "((\"*D1\" (60.0 12.0 0.0) (0.0 0.0 0.0) (60.0 0.0 0.0) 60.0) (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"MTEXT\" \"POINT\" \"POINT\" \"POINT\") (\"*D2\" (30.0 -6.0 0.0) (0.0 0.0 0.0) (30.0 0.0 0.0) 30.0) (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"MTEXT\" \"POINT\" \"POINT\" \"POINT\"))"
               "(setq o (vla-adddimrotated ms (vlax-3d-point 0 0 0) (vlax-3d-point 30 0 0) (vlax-3d-point 0 6 0) 0.0) c (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))) (vla-scaleentity o (vlax-3d-point 0 0 0) 2.0) (list (g '(2 10 13 14 42) o) (blk o) (g '(2 10 13 14 42) c) (blk c))")
      (is-made '("((0.0 1.0 1.0) (-2.0 1.0 1.0) (-2.0 0.0 0.0) (0.0 0.0 0.0))"
                 "((0.0 0.0 0.0) (-2.0 0.0 0.0) (-2.0 1.0 1.0) (0.0 1.0 1.0))")
               "(setq o (vla-add3dface ms (vlax-3d-point 0 0 0) (vlax-3d-point 2 0 0) (vlax-3d-point 2 1 1) (vlax-3d-point 0 1 1))) (g '(10 11 12 13) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0)))")
      (is-made '("(((-3.32742 2.0 0.0) (-1.07503 2.0 0.0)) ((-1.0 2.0 0.0) (3.50477 2.0 0.0)) ((-5.57981 0.0 0.0) (-5.57981 2.0 0.0)) ((-1.07503 1.0 0.0) (3.42974 2.0 0.0)))"
                 "(((-3.25238740444183 2.0 0.0) (-1.0 2.0 0.0)) ((-1.12687584757805 2.0 0.0) (3.37789896130562 2.0 0.0)) ((-5.37789896130562 0.0 0.0) (-5.37789896130562 2.0 0.0)) ((-1.12687584757805 1.0 0.0) (3.37789896130562 2.0 0.0)))")
               "(defun tx (a r) (setq o (vla-addtext ms \"abc\" (vlax-3d-point 1 2 0) 2.0)) (vla-put-rotation o r) (if a (progn (vla-put-alignment o a) (vla-put-textalignmentpoint o (vlax-3d-point 1 2 0)))) o) (mapcar '(lambda (a) (g '(10 11) (vla-mirror (tx a 0.0) (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0)))) (list acalignmentcenter acalignmentright acalignmenttopleft acalignmentmiddleright))")
      (is-made '("(((3.57981 2.0 0.0) 3.14159) ((1.0 -0.0327422 0.0) 3.14159 0))"
                 "(((3.37789896130562 2.0 0.0) 3.14159265358979) ((1.0 -2.0 0.0) 3.14159265358979 4))")
               "(setq o (vla-addtext ms \"abc\" (vlax-3d-point 1 2 0) 2.0)) (vla-put-rotation o pi) (list (g '(10 50) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0))) (g '(10 50 71) (vla-mirror3d o (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 0 0 1))))"))))

(test what-a-transformation-refuses-depends-on-the-product
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made '("ERR"
                 "((6.0 8.0 7.0) (9.0 8.0 7.0))")
               "(setq o (vla-addline ms (vlax-3d-point 1 1 0) (vlax-3d-point 4 1 0))) (vla-transformby o (vlax-tmatrix '((1.0 0.0 0.0 5.0) (0.0 2.0 0.0 6.0) (0.0 0.0 1.0 7.0) (0.0 0.0 0.0 1.0)))) (g '(10 11) o)")
      (is-made '("ERR"
                 "((0.0 0.0 0.0) (0.0 0.0 0.0))")
               "(setq o (vla-addline ms (vlax-3d-point 1 1 0) (vlax-3d-point 4 1 0))) (vla-scaleentity o (vlax-3d-point 0 0 0) 0.0) (g '(10 11) o)")
      (is-made '("ERR"
                 "((1.0 1.0 0.0) (4.0 1.0 0.0))")
               "(setq o (vla-addline ms (vlax-3d-point 1 1 0) (vlax-3d-point 4 1 0))) (g '(10 11) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0)))")
      (is-made "ERR"
               "(vla-transformby (vla-addpoint ms (vlax-3d-point 1 1 0)) (pts '(1.0 0.0)))")
      (is-made "ERR"
               "(vla-mirror (vla-addpoint ms (vlax-3d-point 1 1 0)) (vlax-3d-point 0 0 0))"))))

(test arrays-of-an-entity-give-the-copies
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made '("(8201 ((0.5 0.866025 0.0) (-0.5 0.866025 0.0) (-1.0 1.22465e-16 0.0)))"
                 "(8201 ((0.5 0.866025403784439 0.0) (-0.5 0.866025403784439 0.0) (-1.0 0.0 0.0)))")
               "(setq v (vla-arraypolar (vla-addpoint ms (vlax-3d-point 1 0 0)) 4 pi (vlax-3d-point 0 0 0))) (list (vlax-variant-type v) (mapcar '(lambda (x) (car (g '(10) x))) (vlax-safearray->list (vlax-variant-value v))))")
      (is-made '("((-0.5 0.866025 0.0) (-0.5 -0.866025 0.0))"
                 "((-1.0 0.0 0.0) (1.0 0.0 0.0))")
               "(setq v (vla-arraypolar (vla-addpoint ms (vlax-3d-point 1 0 0)) 3 (* 2 pi) (vlax-3d-point 0 0 0))) (mapcar '(lambda (x) (car (g '(10) x))) (vlax-safearray->list (vlax-variant-value v)))")
      (is-made '("(0 nil)"
                 "(0 NIL)")
               "(setq v (vla-arraypolar (vla-addpoint ms (vlax-3d-point 1 0 0)) 1 pi (vlax-3d-point 0 0 0))) (list (vlax-variant-type v) (vlax-variant-value v))")
      (is-made "ERR"
               "(vla-arraypolar (vla-addpoint ms (vlax-3d-point 1 0 0)) 0 pi (vlax-3d-point 0 0 0))")
      (is-made '("((1.0 12.0 0.0) (21.0 2.0 0.0) (21.0 12.0 0.0) (41.0 2.0 0.0) (41.0 12.0 0.0))"
                 "((21.0 2.0 0.0) (41.0 2.0 0.0) (1.0 12.0 0.0) (21.0 12.0 0.0) (41.0 12.0 0.0))")
               "(setq v (vla-arrayrectangular (vla-addpoint ms (vlax-3d-point 1 2 0)) 2 3 1 10.0 20.0 30.0)) (mapcar '(lambda (x) (car (g '(10) x))) (vlax-safearray->list (vlax-variant-value v)))")
      (is-made '("(8201 1)"
                 "(0 1)")
               "(setq v (vla-arrayrectangular (vla-addpoint ms (vlax-3d-point 1 2 0)) 1 1 1 10.0 20.0 30.0)) (list (vlax-variant-type v) (vla-get-count ms))")
      (is-made "ERR"
               "(vla-arrayrectangular (vla-addpoint ms (vlax-3d-point 1 2 0)) 0 1 1 10.0 20.0 30.0)")
      (is-made '("(((1.0 12.0 0.0) (21.0 2.0 0.0) (21.0 12.0 0.0) (1.0 2.0 30.0) (1.0 12.0 30.0) (21.0 2.0 30.0) (21.0 12.0 30.0)) ((1.0 2.0 30.0)))"
                 "(((1.0 2.0 30.0) (21.0 2.0 0.0) (21.0 2.0 30.0) (1.0 12.0 0.0) (1.0 12.0 30.0) (21.0 12.0 0.0) (21.0 12.0 30.0)) ((1.0 2.0 30.0) (21.0 2.0 0.0) (21.0 2.0 30.0)))")
               "(defun ar (r c l) (mapcar '(lambda (x) (car (g '(10) x))) (vlax-safearray->list (vlax-variant-value (vla-arrayrectangular (vla-addpoint ms (vlax-3d-point 1 2 0)) r c l 10.0 20.0 30.0))))) (list (ar 2 2 2) (ar 1 2 2))"))))

(test offset-and-explode-of-an-entity
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "((((10 1.0 2.0 0.0) (11 4.0 2.0 0.0))) (((10 1.0 2.0 0.0) (40 . 1.5))) (((10 0.0 1.0 0.0) (11 0.0 1.0 0.0))))"
               "(defun off (o d) (mapcar '(lambda (e) (vl-remove-if-not '(lambda (x) (member (car x) '(10 11 40 42))) (entget (vlax-vla-object->ename e)))) (vlax-safearray->list (vlax-variant-value (vla-offset o d))))) (list (off (vla-addline ms (vlax-3d-point 1 1 0) (vlax-3d-point 4 1 0)) 1.0) (off (vla-addcircle ms (vlax-3d-point 1 2 0) 2.0) -0.5) (off (vla-addxline ms (vlax-3d-point 1 1 0) (vlax-3d-point 1 5 0)) 1.0))")
      (is-made '("((10 -0.8 -0.6) (42 . 0.532423) (10 5.0 -0.302776) (42 . 0.0) (10 5.0 3.0) (42 . 0.0))"
                 "((10 -0.8 -0.6) (42 . 0.532422593601453) (10 5.0 -0.302775637731995) (42 . 0.0) (10 5.0 3.0) (42 . 0.0))")
               "(setq o (vla-addlightweightpolyline ms (pts '(0.0 0.0 4.0 0.0 4.0 3.0)))) (vla-setbulge o 0 0.5) (setq e (car (vlax-safearray->list (vlax-variant-value (vla-offset o 1.0))))) (vl-remove-if-not '(lambda (x) (member (car x) '(10 42))) (entget (vlax-vla-object->ename e)))")
      (is-made "ERR"
               "(vla-offset (vla-addcircle ms (vlax-3d-point 1 2 0) 2.0) -3.0)")
      (is-made '("2"
                 "ERR")
               "(setq v (vla-offset (vla-addcircle ms (vlax-3d-point 1 2 0) 2.0) 0.0)) (vla-get-count ms)")
      (is-made '("(((\"ARC\" (2.0 1.5 0.0) 2.5) (\"LINE\" (4.0 0.0 0.0) nil)) nil)"
                 "(((\"ARC\" (2.0 1.5 0.0) 2.5) (\"LINE\" (4.0 0.0 0.0) NIL)) NIL)")
               "(setq o (vla-addlightweightpolyline ms (pts '(0.0 0.0 4.0 0.0 4.0 3.0)))) (vla-setbulge o 0 0.5) (list (mapcar '(lambda (e) (g '(0 10 40) e)) (vlax-safearray->list (vlax-variant-value (vla-explode o)))) (vlax-erased-p o))")
      (is-made "((\"LINE\" (0.0 0.0 0.0) (4.0 0.0 1.0)) (\"LINE\" (4.0 0.0 1.0) (4.0 3.0 2.0)))"
               "(mapcar '(lambda (e) (g '(0 10 11) e)) (vlax-safearray->list (vlax-variant-value (vla-explode (vla-add3dpoly ms (pts '(0.0 0.0 0.0 4.0 0.0 1.0 4.0 3.0 2.0)))))))")
      (is-made '("(((\"LINE\" \"0\" nil (1.0 2.0 0.0) (2.0 2.0 0.0) nil) (\"CIRCLE\" \"0\" 3 (2.0 2.0 0.0) nil 0.5)) nil)"
                 "(((\"LINE\" \"0\" NIL (1.0 2.0 0.0) (2.0 2.0 0.0) NIL) (\"CIRCLE\" \"0\" 3 (2.0 2.0 0.0) NIL 0.5)) ((\"LINE\" \"0\" NIL (1.0 2.0 0.0) (2.0 2.0 0.0) NIL) (\"ELLIPSE\" \"0\" 3 (2.0 2.0 0.0) (0.0 1.0 0.0) 0.5)))")
               "(setq b (vla-add (vla-get-blocks doc) (vlax-3d-point 1 1 0) \"AXB\")) (vla-addline b (vlax-3d-point 1 1 0) (vlax-3d-point 2 1 0)) (vla-put-color (vla-addcircle b (vlax-3d-point 2 1 0) 0.5) 0) (vla-add (vla-get-layers doc) \"AXL\") (defun ex (x y) (setq o (vla-insertblock ms (vlax-3d-point 1 2 0) \"AXB\" x y 1.0 0.0)) (vla-put-layer o \"AXL\") (vla-put-color o 3) (setq v (vlax-variant-value (vla-explode o))) (if (< -1 (vlax-safearray-get-u-bound v 1)) (mapcar '(lambda (e) (g '(0 8 62 10 11 40) e)) (vlax-safearray->list v)))) (list (ex 1.0 1.0) (ex 1.0 2.0))")
      (is-made '("(0.5 3.06162e-17 1.5 3.06162e-17 2.0 0.5 4.0 0.5)"
                 "(0.5 0.0 1.0 0.5 4.0 0.5)")
               "(setq o (vla-addlightweightpolyline ms (pts '(0.0 0.0 2.0 0.0 4.0 0.0)))) (vla-setbulge o 0 1.0) (setq e (car (vlax-safearray->list (vlax-variant-value (vla-offset o -0.5))))) (vlax-safearray->list (vlax-variant-value (vla-get-coordinates e)))"))))

(test the-methods-of-an-entity-are-known-and-notified
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made '("(T T T T T T T T T T T T nil)"
                 "(T T T T T T T T T T T T NIL)")
               "(mapcar '(lambda (n) (vlax-method-applicable-p (vla-addline ms (vlax-3d-point 1 1 0) (vlax-3d-point 4 1 0)) n)) '(TransformBy Mirror Mirror3D Rotate3D ScaleEntity Offset ArrayPolar ArrayRectangular GetXData SetXData GetExtensionDictionary Highlight Explode))")
      (is-made '("(nil nil nil)"
                 "(NIL NIL NIL)")
               "(list (vlax-method-applicable-p (vla-add3dpoly ms (pts '(0.0 0.0 0.0 4.0 0.0 1.0))) 'Offset) (vlax-method-applicable-p (vla-addpoint ms (vlax-3d-point 1 1 0)) 'Offset) (vla-highlight (vla-addpoint ms (vlax-3d-point 1 1 0)) :vlax-true))")
      (is-made '("((\":VLR-objectAppended\" \"CIRCLE\") (\":VLR-objectModified\" \"CIRCLE\") (\":VLR-objectModified\" \"CIRCLE\"))"
                 "((\":VLR-OBJECTAPPENDED\" \"CIRCLE\") (\":VLR-OBJECTMODIFIED\" \"CIRCLE\") (\":VLR-OBJECTMODIFIED\" \"CIRCLE\"))")
               "(setq got nil) (defun cb (r l) (setq got (cons (list (vl-symbol-name (vlr-current-reaction-name)) (cdr (assoc 0 (entget (cadr l))))) got))) (setq o (vla-addcircle ms (vlax-3d-point 1 2 0) 2.0)) (vlr-acdb-reactor nil '((:vlr-objectappended . cb) (:vlr-objectmodified . cb))) (vla-mirror o (vlax-3d-point 0 0 0) (vlax-3d-point 0 1 0)) (vla-scaleentity o (vlax-3d-point 0 0 0) 2.0) (reverse got)"))))

(test extended-data-and-extension-dictionary-through-activex
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made '("(nil ((\"AXAPP\" (1000 . \"z\") (1040 . 1.5) (1070 . 3))) ((\"AXAPP\" (1000 . \"z\") (1040 . 1.5) (1070 . 3)) (\"AXTWO\" (1071 . 70000))) ((\"AXTWO\" (1071 . 70000))) T T)"
                 "(NIL ((\"AXAPP\" (1000 . \"z\") (1040 . 1.5) (1070 . 3))) ((\"AXAPP\" (1000 . \"z\") (1040 . 1.5) (1070 . 3)) (\"AXTWO\" (1071 . 70000))) ((\"AXTWO\" (1071 . 70000))) T T)")
               "(setq o (vla-addpoint ms (vlax-3d-point 1 1 0))) (defun xd (c v) (vla-setxdata o (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger (cons 0 (1- (length c)))) c)) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant (cons 0 (1- (length v)))) v)))) (defun xs () (cdr (assoc -3 (entget (vlax-vla-object->ename o) '(\"*\"))))) (list (xd '(1001 1000 1040 1070) '(\"AXAPP\" \"z\" 1.5 3)) (xs) (progn (xd '(1001 1071) '(\"AXTWO\" 70000)) (xs)) (progn (xd '(1001) '(\"AXAPP\")) (xs)) (vl-catch-all-error-p (vl-catch-all-apply 'xd '((1000) (\"y\")))) (if (tblsearch \"APPID\" \"AXTWO\") t))")
      (is-made '("(2 (1001 1000 1010 1070) (8 8 8197 2) (nil nil) (1001 1000 1010 1070))"
                 "(2 (1001 1000 1010 1070) (8 8 8197 2) (NIL NIL) (1001 1000 1010 1070))")
               "(setq o (vla-addpoint ms (vlax-3d-point 1 1 0))) (regapp \"AXAPP\") (entmod (append (entget (vlax-vla-object->ename o)) '((-3 (\"AXAPP\" (1000 . \"z\") (1010 1.0 2.0 3.0) (1070 . 3)))))) (vla-getxdata o \"AXAPP\" 'ty 'va) (list (vlax-safearray-type ty) (vlax-safearray->list ty) (mapcar 'vlax-variant-type (vlax-safearray->list va)) (progn (vla-getxdata o \"NOPE\" 'ty 'va) (list ty va)) (progn (vla-getxdata o \"\" 'ty 'va) (vlax-safearray->list ty)))")
      (is-made '("(:vlax-false :vlax-true \"AcDbDictionary\" T 1 T (102 360 102) :vlax-false)"
                 "(:VLAX-FALSE :VLAX-TRUE \"AcDbDictionary\" T 1 T (102 360 102) :VLAX-FALSE)")
               "(setq o (vla-addpoint ms (vlax-3d-point 1 1 0)) h0 (vla-get-hasextensiondictionary o) d (vla-getextensiondictionary o)) (vla-addxrecord d \"K\") (list h0 (vla-get-hasextensiondictionary o) (vla-get-objectname d) (equal d (vla-getextensiondictionary o)) (vla-get-count d) (= (vla-get-ownerid d) (vla-get-objectid o)) (mapcar 'car (vl-remove-if-not '(lambda (x) (member (car x) '(102 360))) (entget (vlax-vla-object->ename o)))) (progn (vla-delete d) (vla-get-hasextensiondictionary o)))")
      (is-made '("(\"AcDbDictionary\" :vlax-true T)"
                 "(\"AcDbDictionary\" :VLAX-TRUE T)")
               "(setq l (vla-add (vla-get-layers doc) \"L1\") d (vla-getextensiondictionary l)) (list (vla-get-objectname d) (vla-get-hasextensiondictionary l) (equal d (vla-getextensiondictionary l)))"))))

(test commands-move-every-kind-of-entity
  (%with-activex-checks (dialect)
    (flet ((is-made (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ source))))
      (is-made "((6.0 7.0 0.0) (4.0 0.0 0.0))"
               "(setq e (entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 1.0 2.0 0.0) (11 4.0 0.0 0.0) (40 . 0.5) (41 . 0.0) (42 . 6.28318530717959)))) (command \"_.MOVE\" e \"\" \"0,0\" \"5,5\") (list (cdr (assoc 10 (entget e))) (cdr (assoc 11 (entget e))))")
      (is-made '("((-2.0 1.0 0.0) 2.0708 3.0708)"
                 "((-2.0 1.0 0.0) 2.0707963267949 3.0707963267949)")
               "(setq e (entmakex '((0 . \"ARC\") (10 1.0 2.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 1.5)))) (command \"_.ROTATE\" e \"\" \"0,0\" \"90\") (mapcar '(lambda (k) (cdr (assoc k (entget e)))) '(10 50 51))"))))

;;;; The properties of the entities (activex-emulation-2, slice 6)

(defparameter +property-helpers+
  "(defun en (o) (entget (vlax-vla-object->ename o) '(\"*\"))) (defun p (x y z) (vlax-3d-point x y z)) (defun val (v) (if (= (type v) 'VARIANT) (vlax-safearray->list (vlax-variant-value v)) v)) (defun put (o n v / a r) (setq a (en o) r (vl-catch-all-apply 'vlax-put-property (list o n v))) (if (vl-catch-all-error-p r) 'refused (list (val (vlax-get-property o n)) (vl-remove-if '(lambda (x) (member x a)) (en o))))) (defun ro (o l) (mapcar '(lambda (n) (if (vlax-property-available-p o n t) 'w (if (vlax-property-available-p o n) 'r))) l)) (foreach v '((\"DIMTDEC\" 2) (\"DIMTZIN\" 8) (\"DIMDSEP\" \".\") (\"DIMTOL\" 0) (\"DIMALT\" 0)) (setvar (car v) (cadr v))) "
  "AutoLISP: PUT sets a property and gives its new value and the groups that are new; RO says
what can be read and set, VAL the coordinates in an array.")

(test the-properties-of-an-entity-that-only-read-are-known
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put "(R R R W W R R W nil)"
              "(setq o (vla-addline ms (p 1 1 0) (p 4 1 0))) (ro o '(\"Angle\" \"Delta\" \"Length\" \"Normal\" \"StartPoint\" \"Handle\" \"Hyperlinks\" \"Color\" \"Nope\"))")
      (is-put "(R R R R R W W)"
              "(setq o (vla-addarc ms (p 1 2 0) 2.0 0.5 1.5)) (ro o '(\"ArcLength\" \"Area\" \"StartPoint\" \"EndPoint\" \"TotalAngle\" \"Radius\" \"Thickness\"))")
      (is-put '("(R W W W W)"
                 "(R W W NIL NIL)")
              "(setq o (vla-addspline ms (pts '(0.0 0.0 0.0 4.0 3.0 0.0 8.0 0.0 0.0)) (p 1 1 0) (p 1 -1 0))) (ro o '(\"Degree\" \"Knots\" \"ControlPoints\" \"SplineFrame\" \"KnotParameterization\"))")
      (is-put "T"
              "(setq o (vla-addline ms (p 1 1 0) (p 4 1 0))) (vl-catch-all-error-p (vl-catch-all-apply 'vlax-put-property (list o \"Length\" 5.0)))"))))

(test the-general-properties-of-an-entity-are-set
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put "(REFUSED (\"50\" ((440 . 33554559))) (2.0 ((48 . 2.0))) (30 ((370 . 30))) (1.5 ((39 . 1.5))) ((0.0 0.0 -1.0) ((210 0.0 0.0 -1.0))))"
              "(setq o (vla-addline ms (p 1 1 0) (p 4 1 0))) (list (put o \"Material\" \"Nope\") (put o \"EntityTransparency\" \"50\") (put o \"LinetypeScale\" 2.0) (put o \"Lineweight\" 30) (put o \"Thickness\" 1.5) (put o \"Normal\" (p 0 0 -2)))")
      (is-put "(\"Global\" \"ByBlock\" \"ByLayer\")"
              "(setq o (vla-addline ms (p 1 1 0) (p 4 1 0))) (list (car (put o \"Material\" \"Global\")) (car (put o \"Material\" \"ByBlock\")) (car (put o \"Material\" \"ByLayer\")))")
      (is-put "(1 \"http://example.com\" \"A site\" 0)"
              "(setq o (vla-addline ms (p 1 1 0) (p 4 1 0))) (setq h (vla-get-hyperlinks o)) (vla-add h \"http://example.com\" \"A site\") (list (vla-get-count h) (vla-get-url (vla-item h 0)) (vla-get-urldescription (vla-item h 0)) (progn (vla-delete (vla-item h 0)) (vla-get-count h)))"))))

(test circles-arcs-and-ellipses-are-changed
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put "((3.0 ((40 . 3.0))) (8.0 ((40 . 4.0))) ((5.0 6.0 7.0) ((10 5.0 6.0 7.0))) ((0.0 0.0 -1.0) ((10 -5.0 6.0 -7.0) (210 0.0 0.0 -1.0))) (5.0 6.0 7.0))"
              "(setq o (vla-addcircle ms (p 1 2 0) 2.0)) (list (put o \"Radius\" 3.0) (put o \"Diameter\" 8.0) (put o \"Center\" (p 5 6 7)) (put o \"Normal\" (p 0 0 -1)) (val (vla-get-center o)))")
      (is-put '("((0.25 ((50 . 0.25))) (0.716815 ((51 . 0.716815))) (0.0 0.0 -1.0) \"-0.9378\")"
                 "((0.25 ((50 . 0.25))) (0.716814692820414 ((51 . 0.716814692820414))) (0.0 0.0 -1.0) \"-0.9378\")")
              "(setq o (vla-addarc ms (p 1 2 0) 2.0 0.5 1.5)) (list (put o \"StartAngle\" 0.25) (put o \"EndAngle\" 7.0) (car (put o \"Normal\" (p 0 0 -1))) (rtos (car (val (vla-get-startpoint o))) 2 4))")
      (is-put '("(((0.0 6.0 0.0) ((11 0.0 6.0 0.0))) (1.0 ((40 . 0.166667))) REFUSED (0.5 ((41 . 1.27468))))"
                 "(((0.0 6.0 0.0) ((11 0.0 6.0 0.0))) (1.0 ((40 . 0.166666666666667))) REFUSED (0.5 ((41 . 1.27468434521203))))")
              "(setq o (vla-addellipse ms (p 1 2 0) (p 4 0 0) 0.5)) (list (put o \"MajorAxis\" (p 0 6 0)) (put o \"MinorRadius\" 1.0) (put o \"RadiusRatio\" 2.0) (put o \"StartAngle\" 0.5))"))))

(test polylines-are-given-other-vertices
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put "((0.0 0.0 4.0 0.0 4.0 3.0) ((1.0 1.0 2.0 2.0 3.0 1.0 4.0 4.0) ((90 . 4) (10 1.0 1.0) (10 2.0 2.0) (10 3.0 1.0) (10 4.0 4.0))) (0.5 ((43 . 0.5) (40 . 0.5) (41 . 0.5) (40 . 0.5) (41 . 0.5) (40 . 0.5) (41 . 0.5) (40 . 0.5) (41 . 0.5))) (2.0 ((38 . 2.0))) (1.0 1.0 2.0 2.0))"
              "(setq o (vla-addlightweightpolyline ms (pts '(0.0 0.0 4.0 0.0 4.0 3.0)))) (list (val (vla-get-coordinates o)) (put o \"Coordinates\" (pts '(1.0 1.0 2.0 2.0 3.0 1.0 4.0 4.0))) (put o \"ConstantWidth\" 0.5) (put o \"Elevation\" 2.0) (car (put o \"Coordinates\" (pts '(1.0 1.0 2.0 2.0)))))")
      (is-put '("((1.0 1.0 0.0 2.0 2.0 0.0 3.0 1.0 0.0 4.0 4.0 0.0) 5.9907 REFUSED 0.25)"
                 "((1.0 1.0 0.0 2.0 2.0 0.0 3.0 1.0 0.0 4.0 4.0 0.0) 5.99070478491457 REFUSED 0.25)")
              "(setq o (vla-addpolyline ms (pts '(0.0 0.0 0.0 4.0 0.0 0.0 4.0 3.0 0.0)))) (list (car (put o \"Coordinates\" (pts '(1.0 1.0 0.0 2.0 2.0 0.0 3.0 1.0 0.0 4.0 4.0 0.0)))) (vla-get-length o) (put o \"Type\" 7) (car (put o \"ConstantWidth\" 0.25)))"))))

(test splines-are-fitted-again
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put '("(3 :vlax-true (\"0\" \"1\" \"0\") (\"1.667\" \"4.589\" \"4.577\"))"
                 "(3 :VLAX-TRUE (\"0\" \"1\" \"0\") (\"1.667\" \"4.571\" \"4.429\"))")
              "(setq o (vla-addspline ms (pts '(0.0 0.0 0.0 4.0 3.0 0.0 8.0 0.0 0.0)) (p 1 1 0) (p 1 -1 0))) (list (vla-get-numberoffitpoints o) (vla-get-isplanar o) (mapcar '(lambda (x) (rtos x 2 3)) (car (put o \"StartTangent\" (p 0 1 0)))) (mapcar '(lambda (k) (rtos (nth k (val (vla-get-controlpoints o))) 2 3)) '(4 6 7)))"))))

(test texts-are-changed
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put '("((5.0 ((40 . 5.0))) (0.716815 ((50 . 0.716815))) (0.2 ((51 . 0.2))) (0.5 ((41 . 0.5))) (:vlax-true ((71 . 2))) REFUSED REFUSED)"
                 "((5.0 ((40 . 5.0))) (0.716814692820414 ((50 . 7.0))) (0.2 ((51 . 0.2))) (0.5 ((41 . 0.5))) (:VLAX-TRUE ((71 . 2))) REFUSED (\"Standard\" NIL))")
              "(setq o (vla-addtext ms \"Hello\" (p 1 2 0) 2.5)) (list (put o \"Height\" 5.0) (put o \"Rotation\" 7.0) (put o \"ObliqueAngle\" 0.2) (put o \"ScaleFactor\" 0.5) (put o \"Backward\" :vlax-true) (put o \"Height\" 0.0) (put o \"StyleName\" \"NOPE\"))")
      (is-put '("(2.5 5 2.0 8.33333 REFUSED 30.0 :vlax-true 3 :vlax-false 2)"
                 "(2.5 5 2.0 8.33333333333333 REFUSED 30.0 :VLAX-TRUE 3 :VLAX-FALSE 2)")
              "(setq o (vla-addmtext ms (p 1 2 0) 20.0 \"Hello\")) (list (car (put o \"Height\" 2.5)) (car (put o \"AttachmentPoint\" 5)) (car (put o \"LineSpacingFactor\" 2.0)) (vla-get-linespacingdistance o) (put o \"LineSpacingFactor\" 5.0) (car (put o \"Width\" 30.0)) (car (put o \"BackgroundFill\" :vlax-true)) (cdr (assoc 90 (en o))) (car (put o \"BackgroundFill\" :vlax-false)) (cdr (assoc 90 (en o))))"))))

(test references-and-hatches-are-changed
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put '("(\"B1\" :vlax-false (2.0 ((41 . 2.0))) (0.716815 ((50 . 0.716815))) REFUSED ((3.0 4.0 5.0) ((10 3.0 4.0 5.0))))"
                 "(\"B1\" :VLAX-FALSE (2.0 ((41 . 2.0))) (0.716814692820414 ((50 . 0.716814692820414))) REFUSED ((3.0 4.0 5.0) ((10 3.0 4.0 5.0))))")
              "(setq b (vla-add (vla-get-blocks doc) (p 0 0 0) \"B1\")) (vla-addline b (p 0 0 0) (p 1 0 0)) (setq o (vla-insertblock ms (p 1 2 0) \"B1\" 1.0 1.0 1.0 0.5)) (list (vla-get-effectivename o) (vla-get-isdynamicblock o) (put o \"XScaleFactor\" 2.0) (put o \"Rotation\" 7.0) (put o \"YScaleFactor\" 0.0) (put o \"InsertionPoint\" (p 3 4 5)))")
      (is-put "(\"12.5664\" 1 \"ANSI31\" 2.0 0.5 (\"2\" \"-0.9589\" \"1.7552\" \"0.5\" \"0.5\") 3.0)"
              "(setq c (vla-addcircle ms (p 0 0 0) 2.0) o (vla-addhatch ms 0 \"ANSI31\" :vlax-false)) (vla-appendouterloop o (objs (list c))) (vla-evaluate o) (list (rtos (vla-get-area o) 2 4) (vla-get-numberofloops o) (vla-get-patternname o) (car (put o \"PatternScale\" 2.0)) (car (put o \"PatternAngle\" 0.5)) (mapcar '(lambda (k) (rtos (cdr (assoc k (en o))) 2 4)) '(41 45 46 52 53)) (car (put o \"Elevation\" 3.0)))"))))

(test a-dimension-has-its-own-variables
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put "((\"a\" ((-3 (\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 3) (1000 . \"a<>\") (1002 . \"}\"))))) (2 ((-3 (\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 177) (1070 . 2) (1070 . 3) (1000 . \"a<>\") (1002 . \"}\"))))) (3.0 ((-3 (\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 41) (1040 . 3.0) (1070 . 177) (1070 . 2) (1070 . 3) (1000 . \"a<>\") (1002 . \"}\"))))) \"a\" 2.5 REFUSED)"
              "(command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (setq o (vla-adddimrotated ms (p 0 0 0) (p 30 0 0) (p 15 6 0) 0.0)) (list (put o \"TextPrefix\" \"a\") (put o \"ExtensionLineColor\" 2) (put o \"ArrowheadSize\" 3.0) (vla-get-textprefix o) (getvar \"DIMASZ\") (put o \"PrimaryUnitsPrecision\" 99))")
      (is-put "(\"x<>y\" 2.0 1 0 \";\" :vlax-false 1 2.0)"
              "(setq o (vla-adddimrotated ms (p 0 0 0) (p 30 0 0) (p 15 6 0) 0.0)) (mapcar '(lambda (x) (car (put o (car x) (cadr x)))) '((\"TextOverride\" \"x<>y\") (\"LinearScaleFactor\" 2.0) (\"ToleranceDisplay\" 1) (\"VerticalTextPosition\" 0) (\"DecimalSeparator\" \";\") (\"SuppressTrailingZeros\" :vlax-false) (\"Fit\" 1) (\"ScaleFactor\" 2.0)))"))))

(test the-picture-of-a-dimension-follows-its-properties
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put '("((\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"a30\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"x30y\") (\"LINE\" \"LINE\" \"LINE\" \"INSERT\" \"SOLID\" \"30\") (\"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"30\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"30\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"30.0000\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"28\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"30\\\\S+0.2^-0;\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"3.00E+01\"))"
                 "((\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"a30\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"x30y\") (\"LINE\" \"LINE\" \"LINE\" \"INSERT\" \"SOLID\" \"30\") (\"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"30\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"30\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"30.0000\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"28\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"30\\\\S+0.2^ 0;\") (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"SOLID\" \"3.00E+01\"))")
              "(defun tx (o / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" (cdr (assoc 2 (en o))))))) (while e (setq x (entget e) e (entnext e) r (cons (if (= (cdr (assoc 0 x)) \"MTEXT\") (cdr (assoc 1 x)) (cdr (assoc 0 x))) r))) (vl-remove \"POINT\" (reverse r))) (defun say (l) (setq o (vla-adddimrotated ms (p 0 0 0) (p 30 0 0) (p 15 6 0) 0.0)) (foreach x l (vlax-put-property o (car x) (cadr x))) (tx o)) (mapcar 'say '(((\"TextPrefix\" \"a\")) ((\"TextOverride\" \"x<>y\")) ((\"Arrowhead1Type\" 4)) ((\"ExtLine1Suppress\" :vlax-true)) ((\"DimLine1Suppress\" :vlax-true)) ((\"PrimaryUnitsPrecision\" 4) (\"SuppressTrailingZeros\" :vlax-false)) ((\"RoundDistance\" 7.0)) ((\"ToleranceUpperLimit\" 0.2) (\"ToleranceDisplay\" 2)) ((\"UnitsFormat\" 1))))")
      (is-put "((\"5.54\" \"7.9\" \"0\") (\"24.46\" \"7.9\" \"0\") (\"-1.9\" \"9.66\" \"0\") (\"15\" \"7.9\" \"0\"))"
              "(setq o (vla-adddimrotated ms (p 0 0 0) (p 30 0 0) (p 15 6 0) 0.0)) (mapcar '(lambda (n) (vlax-put-property o \"HorizontalTextPosition\" n) (mapcar '(lambda (x) (rtos x 2 2)) (cdr (assoc 11 (en o))))) '(1 2 3 0))")
      (is-put "(30.0 60.0 :vlax-true REFUSED)"
              "(setq o (vla-adddimrotated ms (p 0 0 0) (p 30 0 0) (p 15 6 0) 0.0)) (list (vla-get-measurement o) (progn (vlax-put-property o \"LinearScaleFactor\" 2.0) (vla-get-measurement o)) (progn (vlax-put-property o \"ExtLine2Suppress\" :vlax-true) (vla-get-extline2suppress o)) (put o \"Measurement\" 5.0))")
      (is-put "(1 1.0 0 (W nil W R))"
              "(setq o (vla-adddimradial ms (p 0 0 0) (p 3 4 0) 8.0)) (list (car (put o \"CenterType\" 1)) (car (put o \"CenterMarkSize\" 1.0)) (vla-get-arrowheadtype o) (ro o '(\"LeaderLength\" \"ExtLine1Point\" \"ArrowheadBlock\" \"Measurement\")))"))))

(test a-leader-has-its-own-variables
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +property-helpers+ source))))
      (is-put '("(1.0 0 3 REFUSED (R W))"
                 "(1.0 0 3 (1 ((71 . 0) (72 . 1) (75 . 0) (76 . 3))) (R W))")
              "(setq o (vla-addleader ms (pts '(0.0 0.0 0.0 2.0 2.0 0.0 5.0 2.0 0.0)) (vla-addmtext ms (p 5 2 0) 0.0 \"note\") 2)) (list (car (put o \"ArrowheadSize\" 1.0)) (vla-get-type o) (car (put o \"DimensionLineColor\" 3)) (put o \"Type\" 9) (ro o '(\"Normal\" \"ScaleFactor\")))"))))

;;;; The parts of entities, materials, layers, blocks and layouts (activex-emulation-2, slice 7)

(defparameter +part-helpers+
  "(defun en (o) (entget (vlax-vla-object->ename o) '(\"*\"))) (defun p (x y z) (vlax-3d-point x y z)) (defun val (v) (if (= (type v) 'VARIANT) (vlax-safearray->list (vlax-variant-value v)) v)) (defun put (o n v / a r) (setq a (en o) r (vl-catch-all-apply 'vlax-put-property (list o n v))) (if (vl-catch-all-error-p r) 'refused (list (val (vlax-get-property o n)) (vl-remove-if '(lambda (x) (member x a)) (en o))))) (defun ro (o l) (mapcar '(lambda (n) (if (vlax-property-available-p o n t) 'w (if (vlax-property-available-p o n) 'r))) l)) (foreach v '((\"DIMTDEC\" 2) (\"DIMTZIN\" 8) (\"DIMDSEP\" \".\") (\"DIMTOL\" 0) (\"DIMALT\" 0)) (setvar (car v) (cadr v))) (defun lw () (vla-addlightweightpolyline ms (pts '(0.0 0.0 4.0 0.0 4.0 3.0)))) (defun spl () (vla-addspline ms (pts '(0.0 0.0 0.0 4.0 3.0 0.0 8.0 0.0 0.0)) (p 1 1 0) (p 1 -1 0))) (defun htch (/ h) (setq h (vla-addhatch ms acHatchPatternTypePredefined \"ANSI31\" :vlax-false)) (vla-appendouterloop h (objs (list (vla-addcircle ms (p 1 2 0) 2.0)))) h) (defun ints (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger (cons 0 (1- (length l)))) l))) (defun bad (f l) (vl-catch-all-error-p (vl-catch-all-apply f l))) (defun gets (o l) (mapcar '(lambda (n) (vlax-get-property o n)) l)) "
  "AutoLISP: +PROPERTY-HELPERS+, LW, SPL and HTCH new entities, BAD whether a call fails, GETS
the values of properties.")

(test the-vertices-of-a-light-polyline-are-changed-one-by-one
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "(0.5 1.0 (nil) (4.0 3.0))"
              "(setq o (lw)) (vla-setwidth o 1 0.5 1.0) (vla-getwidth o 1 'a 'b) (list a b (g '(43) o) (val (vla-get-coordinate o 2)))")
      (is-put "((9.0 9.0 7.0 7.0 4.0 0.0 4.0 3.0 8.0 8.0) T T)"
              "(setq o (lw)) (vla-addvertex o 0 (pts '(9.0 9.0))) (vla-addvertex o 4 (pts '(8.0 8.0))) (vla-put-coordinate o 1 (pts '(7.0 7.0))) (list (val (vla-get-coordinates o)) (bad 'vla-addvertex (list o 9 (pts '(1.0 1.0)))) (bad 'vla-get-coordinate (list o 5)))")
      (is-put '("(nil nil nil)"
                 "(T NONE NONE)")
              "(setq o (lw)) (vla-setwidth o 1 0.5 1.0) (setq a 'none b 'none) (list (bad 'vla-getwidth (list o 9 'a 'b)) a b)"))))

(test the-vertices-of-a-heavy-polyline-are-changed-one-by-one
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "(1.0 2.0 0.0 0.0 0.5 0.0 (0.0 0.0 0.0 4.0 0.0 0.0 9.0 9.0 0.0))"
              "(setq o (vla-addpolyline ms (pts '(0.0 0.0 0.0 4.0 0.0 0.0)))) (vla-setbulge o 0 0.5) (vla-setwidth o 0 1.0 2.0) (vla-appendvertex o (p 9 9 0)) (vla-getwidth o 0 'a 'b) (vla-getwidth o 2 'c 'd) (list a b c d (vla-getbulge o 0) (vla-getbulge o 2) (val (vla-get-coordinates o)))")
      (is-put "((0.0 0.0 0.0 7.0 8.0 9.0 9.0 9.0 5.0) nil nil)"
              "(setq o (vla-add3dpoly ms (pts '(0.0 0.0 0.0 4.0 0.0 1.0)))) (vla-appendvertex o (p 9 9 5)) (vla-put-coordinate o 1 (p 7 8 9)) (list (val (vla-get-coordinates o)) (vlax-method-applicable-p o \"SetBulge\") (vlax-method-applicable-p o \"AddVertex\"))"))))

(test the-edges-of-a-face-are-hidden
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put '("(:vlax-true 0 (2.0 1.0 1.0))"
                 "(:VLAX-FALSE 2 (2.0 1.0 1.0))")
              "(setq o (vla-add3dface ms (p 0 0 0) (p 2 0 0) (p 2 1 1) (p 0 1 1))) (vla-setinvisibleedge o 1 :vlax-true) (list (vla-getinvisibleedge o 0) (cdr (assoc 70 (en o))) (val (vla-get-coordinate o 2)))"))))

(test the-points-of-a-spline-are-changed-one-by-one
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "((2.0 5.0 0.0) 0)"
              "(setq o (spl)) (vla-setcontrolpoint o 1 (p 2 5 0)) (list (val (vla-getcontrolpoint o 1)) (vla-get-numberoffitpoints o))")
      (is-put "(4 (0.0 0.0 0.0 3.0 3.0 0.0 8.0 0.0 0.0) (3.0 3.0 0.0) 5)"
              "(setq o (spl)) (vla-addfitpoint o 1 (p 2 2 0)) (setq r (vla-get-numberoffitpoints o)) (vla-deletefitpoint o 2) (vla-setfitpoint o 1 (p 3 3 0)) (list r (val (vla-get-fitpoints o)) (val (vla-getfitpoint o 1)) (vla-get-numberofcontrolpoints o))")
      (is-put '("(((8.0 0.0 0.0) (-0.707107 0.707107 0.0)) 0 nil :vlax-true)"
                 "(((8.0 0.0 0.0) (0.0 0.0 0.0)) 0 T :VLAX-FALSE)")
              "(setq o (spl)) (vla-reverse o) (setq r (list (val (vla-getfitpoint o 0)) (val (vla-get-starttangent o)))) (vla-purgefitdata o) (list r (vla-get-numberoffitpoints o) (bad 'vla-setweight (list o 1 2.0)) (vla-get-isrational o))"))))

(test a-hatch-is-given-another-pattern-and-another-loop
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put '("(\"ANSI37\" 2.0 2 9.42478 T)"
                 "(\"ANSI37\" 2.0 2 9.42477796076938 T)")
              "(setq o (htch)) (vla-put-patternscale o 2.0) (vla-setpattern o acHatchPatternTypePredefined \"ANSI37\") (vla-insertloopat o 1 0 (objs (list (vla-addcircle ms (p 1 2 0) 1.0)))) (list (vla-get-patternname o) (vla-get-patternscale o) (vla-get-numberofloops o) (vla-get-area o) (bad 'vla-setpattern (list o 1 \"NOPE\")))"))))

(test meshes-are-made
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "(\"AcDbPolygonMesh\" 2 3 49 (0.0 0.0 0.0 5.0 5.0 5.0 2.0 0.0 0.0 0.0 1.0 1.0 1.0 1.0 1.0 2.0 1.0 1.0) T)"
              "(setq o (vla-add3dmesh ms 2 3 (pts '(0.0 0.0 0.0 1.0 0.0 0.0 2.0 0.0 0.0 0.0 1.0 1.0 1.0 1.0 1.0 2.0 1.0 1.0)))) (vla-put-mclose o :vlax-true) (vla-put-nclose o :vlax-true) (vla-put-coordinate o 1 (p 5 5 5)) (list (vla-get-objectname o) (vla-get-mvertexcount o) (vla-get-nvertexcount o) (cdr (assoc 70 (en o))) (val (vla-get-coordinates o)) (bad 'vla-add3dmesh (list ms 1 2 (pts '(0.0 0.0 0.0 1.0 0.0 0.0)))))")
      (is-put "(\"AcDbPolyFaceMesh\" 1 4 (0.0 0.0 0.0 1.0 0.0 0.0 1.0 1.0 0.0 0.0 1.0 0.0) ((128 1) (192 0) (192 0) (192 0) (192 0)))"
              "(setq o (vla-addpolyfacemesh ms (pts '(0.0 0.0 0.0 1.0 0.0 0.0 1.0 1.0 0.0 0.0 1.0 0.0)) (ints '(1 2 3 4)))) (setq e (entnext (vlax-vla-object->ename o)) r nil) (while (= (cdr (assoc 0 (entget e))) \"VERTEX\") (setq r (cons (list (cdr (assoc 70 (entget e))) (cdr (assoc 71 (entget e)))) r) e (entnext e))) (list (vla-get-objectname o) (vla-get-numberoffaces o) (vla-get-numberofvertices o) (val (vla-get-coordinates o)) r)"))))

(test a-tolerance-is-made
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "(\"AcDbFcf\" \"abc\" (1.0 2.0 0.0) (1.0 0.0 0.0) \"Standard\" 1.0)"
              "(setq o (vla-addtolerance ms \"{\\\\Fgdt;j}%%v0.1\" (p 1 2 0) (p 2 0 0))) (vla-put-textstring o \"abc\") (list (vla-get-objectname o) (vla-get-textstring o) (val (vla-get-insertionpoint o)) (val (vla-get-directionvector o)) (vla-get-textstyle o) (vla-get-scalefactor o))"))))

(test objects-are-copied-to-a-block
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "((\"AcDbPolyline\" \"AcDbCircle\") 1 (0.0 0.0 0.0 4.0 0.0 0.0))"
              "(setq r (vla-copyobjects doc (objs (list (lw) (vla-addcircle ms (p 1 2 0) 1.0))))) (setq b (vla-add (vla-get-blocks doc) (p 0 0 0) \"S7B\")) (vla-copyobjects doc (objs (list (vla-addpolyline ms (pts '(0.0 0.0 0.0 4.0 0.0 0.0))))) b) (list (mapcar 'vla-get-objectname (val r)) (vla-get-count b) (val (vla-get-coordinates (vla-item b 0))))"))))

(test the-constant-attributes-of-a-reference-are-found
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "(\"TAG\" :vlax-true :vlax-false :vlax-false \"val\")"
              "(setq b (vla-add (vla-get-blocks doc) (p 0 0 0) \"S7C\")) (vla-addattribute b 2.0 acAttributeModeConstant \"Prompt\" (p 0 0 0) \"TAG\" \"val\") (setq o (vla-insertblock ms (p 0 0 0) \"S7C\" 1.0 1.0 1.0 0.0) a (car (val (vla-getconstantattributes o)))) (list (vla-get-tagstring a) (vla-get-constant a) (vla-get-invisible a) (vla-get-lockposition a) (vla-fieldcode a))"))))

(test new-entities-have-the-active-material
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "((3 4 \"Oak\" \"wood\" \"Oak\" \"Oak\") \"ByLayer\")"
              "(setq m (vla-get-materials doc) r (vla-get-count m) o (vla-add m \"Oak\")) (vla-put-description o \"wood\") (vla-put-activematerial doc o) (setq l (vla-addline ms (p 0 0 0) (p 1 0 0))) (setq r (list r (vla-get-count m) (vla-get-name o) (vla-get-description o) (getvar \"CMATERIAL\") (vla-get-material l))) (vla-put-activematerial doc (vla-item m \"ByLayer\")) (list r (vla-get-name (vla-get-activematerial doc)))"))))

(test layers-blocks-and-layouts-have-their-properties
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ source))))
      (is-put "((\"\" -3 \"Global\" \"Color_7\" :vlax-false :vlax-false) \"walls\" 30 T nil)"
              "(setq o (vla-add (vla-get-layers doc) \"S7L\")) (setq r (gets o '(\"Description\" \"Lineweight\" \"Material\" \"PlotStyleName\" \"Used\" \"ViewportDefault\"))) (vla-put-description o \"walls\") (vla-put-lineweight o 30) (list r (vla-get-description o) (cdr (assoc 370 (entget (tblobjname \"LAYER\" \"S7L\")))) (bad 'vla-put-lineweight (list o 31)) (vlax-property-available-p o \"Used\" t))")
      (is-put "(((1.0 2.0 0.0) 0 0 :vlax-true \"\" :vlax-false) (6 1 :vlax-false \"note\") 0 \"note\" (3.0 4.0 0.0) T)"
              "(setq o (vla-add (vla-get-blocks doc) (p 1 2 0) \"S7D\")) (setq r (cons (val (vla-get-origin o)) (gets o '(\"Units\" \"BlockScaling\" \"Explodable\" \"Comments\" \"IsLayout\")))) (vla-put-units o 6) (vla-put-blockscaling o 1) (vla-put-explodable o :vlax-false) (vla-put-comments o \"note\") (vla-put-origin o (p 3 4 0)) (setq b (tblsearch \"BLOCK\" \"S7D\")) (list r (gets o '(\"Units\" \"BlockScaling\" \"Explodable\" \"Comments\")) (cdr (assoc 70 b)) (cdr (assoc 4 b)) (cdr (assoc 10 b)) (bad 'vla-put-islayout (list o :vlax-true)))")
      (is-put "(\"Model\" nil (:vlax-false 0 0 0 \"\" :vlax-true :vlax-false) 1 :vlax-true \"Solid line\")"
              "(setq o (vla-get-layout ms)) (list (vla-get-name o) (vlax-property-available-p o \"ModelType\" t) (gets o '(\"CenterPlot\" \"PlotRotation\" \"PlotType\" \"StandardScale\" \"StyleSheet\" \"UseStandardScale\" \"PlotHidden\")) (progn (vla-put-plotrotation o 1) (vla-put-centerplot o :vlax-true) (vla-get-plotrotation o)) (vla-get-centerplot o) (vla-get-description (vla-item (vla-get-linetypes doc) \"Continuous\")))"))))

(defparameter +fit-helpers+
  "(defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (defun vs (o / e r d) (setq e (entnext (vlax-vla-object->ename o))) (while (= (cdr (assoc 0 (setq d (entget e)))) \"VERTEX\") (setq r (cons (rd (list (cadr (assoc 10 d)) (caddr (assoc 10 d)) (if (assoc 42 d) (cdr (assoc 42 d)) 0.0) (cdr (assoc 70 d)))) r) e (entnext e))) (reverse r)) (defun hd (o) (list (cdr (assoc 70 (en o))) (cdr (assoc 75 (en o))) (vla-get-type o))) (defun pl (l) (vla-addpolyline ms (pts l))) (setq l1 '(0.0 0.0 0.0 4.0 0.0 0.0 4.0 3.0 0.0) l2 '(0.0 0.0 0.0 10.0 0.0 0.0 14.0 8.0 0.0 2.0 9.0 0.0 0.0 4.0 0.0)) (setvar \"SPLINESEGS\" 8) "
  "AutoLISP: RD rounds, VS the (X Y BULGE FLAGS) of the vertices of a polyline, HD its groups 70
and 75 and its Type, PL a new one.")

(defmacro %with-fit-checks (&body body)
  `(%with-activex-checks (dialect)
     (flet ((is-fit (expected source)
              (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ +fit-helpers+
                                              source))))
       ,@body)))

(test arcs-are-fitted-to-a-polyline
  (%with-fit-checks
    (is-fit "(1 ((0.0 0.0 0.236 0) (2.0 -1.0 0.236 1) (4.0 0.0 0.162 0) (4.5 1.5 0.162 1) (4.0 3.0 0.0 0)))"
            "(setq o (pl l1)) (vla-put-type o 1) (list (vla-get-type o) (vs o))")
    (is-fit "((2 0 1) ((0.0 0.0 0.148 0) (5.101 -1.544 0.154 1) (10.0 0.0 0.125 0) (13.593 4.164 0.181 1) (14.0 8.0 0.319 0) (9.467 11.826 0.226 1) (2.0 9.0 0.096 0) (0.56 6.764 0.091 1) (0.0 4.0 0.0 0)))"
            "(setq o (pl l2)) (vla-put-type o 1) (list (hd o) (vs o))")
    (is-fit "((3 0 1) (0.0 0.0 0.367 0) (2.711 -2.298 0.154 1) (-0.166 2.009 0.041 1))"
            "(setq o (pl l2)) (vla-put-closed o :vlax-true) (vla-put-type o 1) (setq v (vs o)) (list (hd o) (car v) (cadr v) (last v))")
    ;; a point twice, and back on its steps
    (is-fit "(((0.0 0.0 0.0 0) (1.0 0.0 0.0 0) (1.0 0.0 0.0 0) (2.0 1.0 0.0 0)) ((0.0 0.0 0.0 0) (1.0 0.0 0.0 0) (0.0 0.0 -0.414 0) (-0.293 0.293 -0.199 1) (0.0 1.0 0.0 0)))"
            "(setq a (pl '(0.0 0.0 0.0 1.0 0.0 0.0 1.0 0.0 0.0 2.0 1.0 0.0)) b (pl '(0.0 0.0 0.0 1.0 0.0 0.0 0.0 0.0 0.0 0.0 1.0 0.0))) (vla-put-type a 1) (vla-put-type b 1) (list (vs a) (vs b))")
    ;; closed, with a point twice: as many vertices as before, and the arcs
    (is-fit "((0.0 0.0 0.0 0) (0.0 0.0) 3)"
            "(setq o (pl '(0.0 0.0 0.0 0.0 0.0 0.0 4.0 0.0 0.0 4.0 3.0 0.0))) (vla-put-closed o :vlax-true) (vla-put-type o 1) (setq v (vs o)) (list (car v) (list (car (cadr v)) (cadr (cadr v))) (length (vl-remove-if-not '(lambda (x) (= 1 (last x))) v)))")))

(test splines-are-fitted-to-a-polyline
  (%with-fit-checks
    (is-fit "((4 5 2) ((0.0 0.0 0.0 16) (0.0 0.0 0.0 8) (0.938 0.047 0.0 8) (1.75 0.188 0.0 8) (2.438 0.422 0.0 8) (3.0 0.75 0.0 8) (3.438 1.172 0.0 8) (3.75 1.688 0.0 8) (3.938 2.297 0.0 8) (4.0 3.0 0.0 8) (4.0 0.0 0.0 16) (4.0 3.0 0.0 16)))"
            "(setq o (pl l1)) (vla-put-type o 2) (list (hd o) (vs o))")
    (is-fit "((4 6 3) 9 (1.32 0.006 0.0 8) (3.5 0.375 0.0 8))"
            "(setq o (pl l1)) (vla-put-type o 3) (list (hd o) (length (vlax-get o 'Coordinates)) (nth 2 (vs o)) (nth 5 (vs o)))")
    (is-fit "((5 6 3) 45 (9.0 1.333 0.0 8) (9.825 1.891 0.0 8) (8.083 0.895 0.0 8))"
            "(setq o (pl l2)) (vla-put-closed o :vlax-true) (vla-put-type o 3) (setq v (vs o)) (list (hd o) (length v) (cadr v) (caddr v) (nth 40 v))")
    (is-fit "((5 5 2) 45 (5.0 0.0 0.0 8))"
            "(setq o (pl l2)) (vla-put-closed o :vlax-true) (vla-put-type o 2) (setq v (vs o)) (list (hd o) (length v) (cadr v))")
    (is-fit "(((12 6 2) (3.383 0.176 0.0 40)) ((12 5 1) (2.375 0.063 0.0 40)))"
            "(defun s (n / o) (setq o (vla-add3dpoly ms (pts '(0.0 0.0 0.0 10.0 0.0 1.0 14.0 8.0 2.0 2.0 9.0 3.0 0.0 4.0 4.0)))) (vla-put-type o n) (list (hd o) (caddr (vs o)))) (list (s 2) (s 1))")
    ;; the number of points, and arcs between them
    (is-fit "((7.481 1.12 0.0 8) ((0.0 0.0 0.0 16) (0.0 0.0 0.105 8) (1.478 -0.252 0.113 1) (2.815 0.111 0.038 8)))"
            "(setvar \"SPLINESEGS\" 3) (setq o (pl l2)) (vla-put-type o 3) (setq r (caddr (vs o))) (setvar \"SPLINESEGS\" -3) (setq o (pl l1)) (vla-put-type o 3) (setq v (vs o)) (setvar \"SPLINESEGS\" 8) (list r (list (car v) (cadr v) (caddr v) (nth 3 v)))")
    ;; the widths go from the first to the last; the frame keeps its bulges on AutoCAD
    (is-fit '("((1.0 2.0) (1.0 0.923) (0.923 0.854) 0.5)"
              "((1.0 2.0) (1.0 0.923) (0.923 0.854) 0.0)")
            "(setq o (pl l2)) (vla-setbulge o 1 0.5) (vla-setwidth o 0 1.0 2.0) (vla-put-type o 2) (setq e (vlax-vla-object->ename o) r nil) (repeat 3 (setq e (entnext e) r (cons (rd (list (cdr (assoc 40 (entget e))) (cdr (assoc 41 (entget e))))) r))) (append (reverse r) (list (vla-getbulge o 1)))")
    (is-fit "((0.0 0.0 0.0 10.0 0.0 0.0 14.0 8.0 0.0 2.0 9.0 0.0 0.0 4.0 0.0) 26.476 64.558)"
            "(setq o (pl l2)) (vla-put-type o 3) (list (vlax-get o 'Coordinates) (rd (vlax-get o 'Length)) (rd (vlax-get o 'Area)))")))

(test a-fitted-polyline-goes-back-and-follows-its-vertices
  (%with-fit-checks
    (is-fit '("((0 0 0) (0 0 0) ((0.0 0.0 0.0 0) (4.0 0.0 0.0 0) (4.0 3.0 0.0 0)) ((0.0 0.0 0.236 0) (4.0 0.0 0.162 0) (4.0 3.0 0.0 0)))"
              "((0 6 0) (0 0 0) ((0.0 0.0 0.0 0) (4.0 0.0 0.0 0) (4.0 3.0 0.0 0)) ((0.0 0.0 0.236 0) (4.0 0.0 0.162 0) (4.0 3.0 0.0 0)))")
            "(setq a (pl l1) b (pl l1)) (vla-put-type a 2) (vla-put-type a 3) (vla-put-type a 0) (vla-put-type b 1) (vla-put-type b 0) (list (hd a) (hd b) (vs a) (vs b))")
    ;; the vertices made stay with their polyline: what was made since comes after its end
    (is-fit "(\"POLYLINE\" \"VERTEX\" \"VERTEX\" \"VERTEX\" \"VERTEX\" \"VERTEX\" \"SEQEND\" \"POINT\" \"CIRCLE\")"
            "(setq o (pl l1)) (vla-addpoint ms (p 1 1 0)) (vla-addcircle ms (p 1 1 0) 1.0) (vla-put-type o 1) (setq e (vlax-vla-object->ename o) r nil) (while e (setq r (cons (cdr (assoc 0 (entget e))) r) e (entnext e))) (reverse r)")
    ;; two points: an arc is a line, there is no spline
    (is-fit '("((2 0 1) 2 T (0 0 0))" "((2 0 1) 2 nil (0 0 0))")
            "(setq o (pl '(0.0 0.0 0.0 4.0 0.0 0.0)) b (pl '(0.0 0.0 0.0 4.0 0.0 0.0))) (vla-put-type o 1) (list (hd o) (length (vs o)) (bad 'vla-put-type (list b 3)) (hd b))")
    (is-fit "(T T)" "(list (bad 'vla-put-type (list (pl l1) 4)) (bad 'vla-put-type (list (vla-add3dpoly ms (pts l1)) 3)))")
    ;; other vertices, closed: the curve goes with them
    (is-fit "(12 (1.875 0.094 0.0 8) (0.0 0.0 0.0 8.0 0.0 0.0 8.0 6.0 0.0) 27 (4.0 0.0 0.0 8))"
            "(setq o (pl l1)) (vla-put-type o 2) (vla-put-coordinates o (pts '(0.0 0.0 0.0 8.0 0.0 0.0 8.0 6.0 0.0))) (setq r (list (length (vs o)) (caddr (vs o)) (vlax-get o 'Coordinates))) (vla-put-closed o :vlax-true) (append r (list (length (vs o)) (cadr (vs o))))")
    ;; the pieces and the offset are those of the curve
    (is-fit "(8 \"AcDbLine\" 0 9 9)"
            "(setq o (pl l1)) (vla-put-type o 2) (setq x (val (vla-explode o)) f (car (val (vla-offset o 0.1)))) (list (length x) (vla-get-objectname (car x)) (vla-get-type f) (length (vs f)) (length (vl-remove-if-not '(lambda (v) (= 8 (last v))) (cdr (vs o)))))")))

(test the-offset-of-an-ellipse-or-a-spline-is-a-spline
  (%with-fit-checks
    ;; how far it is from the ellipse: OFFSET-SPLINES-KEEP-THEIR-DISTANCE of cador
    (is-fit '("(\"AcDbSpline\" 11 3 (5.5 2.0 0.0))" "(\"AcDbSpline\" 9 3 (5.5 2.0 0.0))")
            "(setq o (car (val (vla-offset (vla-addellipse ms (p 1 2 0) (p 4 0 0) 0.5) 0.5)))) (list (vla-get-objectname o) (cdr (assoc 70 (en o))) (cdr (assoc 71 (en o))) (rd (cdr (assoc 10 (en o)))))")
    (is-fit '("(8 (-0.354 0.354 0.0) (8.354 0.354 0.0))" "(8 (0.354 0.354 0.0) T)")
            "(setq o (car (val (vla-offset (spl) -0.5))) d (en o) z (rd (cdr (assoc 10 (reverse d))))) (list (cdr (assoc 70 d)) (rd (cdr (assoc 10 d))) (if (= (car z) 8.354) z T))")
    (is-fit "(T T)"
            "(list (bad 'vla-offset (list (vla-addellipse ms (p 1 2 0) (p 4 0 0) 0.5) -3.0)) (bad 'vla-offset (list (vla-addspline ms (pts '(0.0 0.0 0.0 4.0 3.0 1.0 8.0 0.0 0.0 9.0 1.0 7.0)) (p 0 0 0) (p 0 0 0)) 0.5)))")))

(test multilines-are-made-through-activex
  (%with-fit-checks
    (is-fit '("((\"MLINE\" \"STANDARD\" 1.0 1 1 3 2 (0.0 0.0 5.0)) ((0.0 0.0 5.0) (4.0 0.0 5.0) (4.0 3.0 5.0)) (0.5 -0.5 0.707 -0.707 0.5 -0.5) (-0.707 0.707 0.0) \"AcDbMline\" 40)"
              "((\"MLINE\" \"Standard\" 20.0 0 1 3 0 (0.0 0.0 5.0)) ((0.0 0.0 5.0) (4.0 0.0 5.0) (4.0 3.0 5.0)) (0.0 -20.0 0.0 -28.284 0.0 -20.0) (-0.707 0.707 0.0) \"AcDbMline\" NONE)")
            "(defun ml (l) (vla-addmline ms (pts l))) (defun fr (d / a n r) (foreach x d (cond ((= 74 (car x)) (setq n T)) ((and n (= 41 (car x))) (setq n nil r (cons (rd (cdr x)) r))))) (reverse r)) (defun of (d k) (mapcar 'cdr (vl-remove-if '(lambda (x) (/= k (car x))) d))) (setvar \"CMLSCALE\" 20.0) (setvar \"CMLJUST\" 0) (setq o (ml '(0.0 0.0 5.0 4.0 0.0 1.0 4.0 3.0 7.0)) d (en o)) (list (g '(0 2 40 70 71 72 73 10) o) (of d 11) (fr d) (rd (cadr (of d 13))) (vla-get-objectname o) (if (vl-catch-all-error-p (setq r (vl-catch-all-apply 'vla-get-entitytype (list o)))) 'none r))")
    ;; back on its steps, a point twice, one point
    (is-fit '("((0.5 -0.5 5000.0 -5000.0 0.5 -0.5) ((0.0 1.0 0.0) (1.0 0.0 0.0) (1.0 0.0 0.0)) T)"
              "((1.0 -1.0 -1000.0 1000.0 1.0 -1.0) ((1.0 0.0 0.0) (1.0 0.0 0.0) (1.0 0.0 0.0)) nil)")
            "(defun ml (l) (vla-addmline ms (pts l))) (defun fr (d / a n r) (foreach x d (cond ((= 74 (car x)) (setq n T)) ((and n (= 41 (car x))) (setq n nil r (cons (rd (cdr x)) r))))) (reverse r)) (defun of (d k) (mapcar 'cdr (vl-remove-if '(lambda (x) (/= k (car x))) d))) (setvar \"CMLSCALE\" 2.0) (setvar \"CMLJUST\" 1) (list (fr (en (ml '(0.0 0.0 0.0 4.0 0.0 0.0 0.0 0.0 0.0)))) (of (en (ml '(0.0 0.0 0.0 0.0 0.0 0.0 4.0 0.0 0.0))) 12) (bad 'ml (list '(0.0 0.0 0.0))))")
    ;; BricsCAD computes the distances again when the scale or the justification changes,
    ;; AutoCAD when the points do
    (is-fit '("((0.5 -0.5) (3.0 0.0) (6.0 0.0) (5.0 5.0 0.0) T (W R W W nil nil))"
              "((0.0 -3.0) (3.0 0.0) (6.0 0.0) (5.0 5.0 0.0) nil (W R W W nil nil))")
            "(defun fr (d / a n r) (foreach x d (cond ((= 74 (car x)) (setq n T)) ((and n (= 41 (car x))) (setq n nil r (cons (rd (cdr x)) r))))) (setq r (reverse r)) (list (car r) (cadr r))) (setvar \"CMLSCALE\" 1.0) (setvar \"CMLJUST\" 0) (setq o (vla-addmline ms (pts l1)) k (ro o '(\"Coordinates\" \"StyleName\" \"MLineScale\" \"Justification\" \"Length\" \"Closed\"))) (vla-put-mlinescale o 3.0) (setq r (list (fr (en o)))) (vla-put-justification o 2) (vla-put-coordinates o (pts '(1.0 1.0 0.0 5.0 1.0 0.0 5.0 5.0 0.0 0.0 5.0 0.0))) (setq r (cons (fr (en o)) r) h (cdr (assoc 11 (cdr (member (assoc 11 (cdr (member (assoc 11 (en o)) (en o)))) (en o)))))) (vla-scaleentity o (p 0 0 0) 2.0) (append (reverse r) (list (fr (en o)) h (bad 'vla-put-justification (list o 5)) k))")
    (is-fit '("((0.0 -0.5 0.0) (4.5 3.0 0.0))" "((0.0 -1.0 0.0) (5.0 3.0 0.0))")
            "(setvar \"CMLSCALE\" 1.0) (setvar \"CMLJUST\" 0) (vla-getboundingbox (vla-addmline ms (pts l1)) 'a 'b) (list (vlax-safearray->list a) (vlax-safearray->list b))")))

(test the-radius-dimension-with-a-jog-is-made
  (%with-fit-checks
    (is-fit "((\"LARGE_RADIAL_DIMENSION\" 41 100.0 (100.0 0.0 0.0) (50.0 20.0 0.0) (70.0 10.0 0.0) (78.75 1.901 0.0)) \"AcDbRadialDimensionLarge\" (\"LINE\" \"LINE\" \"LINE\" \"SOLID\" \"MTEXT\" \"POINT\" \"POINT\" \"POINT\") ((70.0 10.0 0.0) 0.785 0 \"\"))"
            "(defun rl (c h v j a) (vla-adddimradiallarge ms c h v j a)) (setq o (rl (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 70 10 0) 0.785398)) (list (rd (g '(0 70 42 15 13 14 11) o)) (vla-get-objectname o) (blk o) (rd (list (val (vla-get-joglocation o)) (vla-get-jogangle o) (vla-get-arrowheadtype o) (vla-get-textoverride o))))")
    ;; where the jog is
    (is-fit '("((56.927 45.903 0.0) (70.414 10.0 0.0) (75.0 10.0 0.0))"
              "((50.0 50.0 0.0) (70.0 5.0 0.0) (30.0 0.0 0.0))")
            "(defun j (c h v j a) (rd (val (vla-get-joglocation (vla-adddimradiallarge ms c h v j a))))) (list (j (p 0 0 0) (p 60 80 0) (p 60 20 0) (p 50 50 0) 1.0) (j (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 70 5 0) 0.785398) (j (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 30 0 0) 0.785398))")
    (is-fit '("((78.957 1.901 0.0) (4.573 9.258 0.0))" "((81.25 1.901 0.0) (-0.07 3.068 0.0))")
            "(defun at (c h v j a) (rd (val (vla-get-textposition (vla-adddimradiallarge ms c h v j a))))) (list (at (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 70 5 0) 0.785398) (at (p 0 0 0) (p 3 4 0) (p 1 0 0) (p 2 2 0) 0.7))")
    ;; the angle: 5 to 90 degrees
    (is-fit '("((nil 78.75) (1.571 83.75) (nil 78.75))" "(ERR (1.571 83.75) ERR)")
            "(command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun an (a / o) (if (bad 'vla-adddimradiallarge (list ms (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 70 10 0) a)) 'err (progn (setq o (vla-adddimradiallarge ms (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 70 10 0) a)) (rd (list (cdr (assoc 1040 (cdadr (assoc -3 (en o))))) (cadr (assoc 11 (en o)))))))) (list (an 0.05) (an 1.5708) (an 1.58))")
    ;; its properties draw it again, and it moves
    (is-fit '("(80.54 (65.0 5.0 0.0) (1.0 80.54 1.901) nil)" "(80.54 (65.0 5.0 0.0) (1.0 80.54 1.901) R)")
            "(setq o (vla-adddimradiallarge ms (p 0 0 0) (p 100 0 0) (p 50 20 0) (p 70 10 0) 0.785398)) (vla-put-jogangle o 1.0) (vla-put-textoverride o \"a<>\") (setq r (rd (car (val (vla-get-textposition o))))) (vla-put-overridecenter o (p 40 10 0)) (vla-put-joglocation o (p 65 5 0)) (list r (val (vla-get-joglocation o)) (progn (vla-put-overridecenter o (p 50 20 0)) (vla-put-joglocation o (p 70 10 0)) (vla-move o (p 0 0 0) (p 0 0 0)) (rd (list (vla-get-jogangle o) (car (val (vla-get-textposition o))) (cadr (val (vla-get-textposition o)))))) (car (ro o '(\"ExtensionLineColor\"))))")))

(defparameter +gradient-helpers+
  "(defun gr (n / h) (setq h (vla-addhatch ms 0 n :vlax-false 1)) (vla-appendouterloop h (objs (list (vla-addcircle ms (p 1 2 0) 2.0)))) h) (defun gg (o) (mapcar '(lambda (k) (mapcar 'cdr (vl-remove-if '(lambda (x) (/= k (car x))) (en o)))) '(2 76 450 460 63 421 470))) ")

(test gradients-are-made-through-activex
  (%with-fit-checks
    (flet ((is-gradient (expected source)
             (is-fit expected (concatenate 'string +gradient-helpers+ source))))
      (is-gradient '("(((\"SOLID\") (0) (1) (0.0) (5 7) (255 16777215) (\"LINEAR\")) 1 :vlax-true (5 0 0 255) 12.566)"
                     "(((\"SOLID\") (1) (1) (0.0) (7 18) (16777215 0) (\"linear\")) 1 :vlax-true (7 255 255 255) 12.566)")
                   "(setq o (gr \"linear\") c (vla-get-gradientcolor1 o)) (list (gg o) (vla-get-hatchobjecttype o) (vla-get-gradientcentered o) (gets c '(\"ColorIndex\" \"Red\" \"Green\" \"Blue\")) (rd (vla-get-area o)))")
      (is-gradient '("(T T T T)" "(nil nil nil T)")
                   "(list (bad 'gr '(\"NOPE\")) (bad 'vla-addhatch (list ms 1 \"LINEAR\" :vlax-false 1)) (bad 'vla-put-gradientname (list (gr \"LINEAR\") \"NOPE\")) (bad 'vla-addhatch (list ms 0 \"LINEAR\" :vlax-false 7)))")
      (is-gradient '("(((\"SOLID\") (0) (1) (0.5) (168 3) (660510 65280) (\"CURVED\")) :vlax-false 3 (-3 (\"GradientColor2ACI\" (1070 . 3))))"
                     "(((\"SOLID\") (1) (1) (0.5) (168 3) (660510) (\"CURVED\")) :vlax-false 3 nil)")
                   "(setq o (gr \"LINEAR\") c (vla-get-gradientcolor1 o)) (vla-put-gradientangle o 0.5) (vla-put-gradientcentered o :vlax-false) (vla-put-gradientname o \"CURVED\") (vla-setrgb c 10 20 30) (vla-put-gradientcolor1 o c) (vla-put-colorindex c 3) (vla-put-gradientcolor2 o c) (list (gg o) (vla-get-gradientcentered o) (vla-get-colorindex (vla-get-gradientcolor2 o)) (assoc -3 (en o)))")
      ;; from a pattern, back, and a pattern again
      (is-gradient '("(((\"SOLID\") (1) (1) (0.0) (5 7) (255 16777215) (\"LINEAR\")) 1 0 T \"SOLID\")"
                     "(((\"SOLID\") (1) nil nil nil nil nil) 0 0 nil \"ANSI31\")")
                   "(setq o (htch)) (vla-put-gradientname o \"LINEAR\") (vla-put-hatchobjecttype o 1) (setq r (list (gg o) (vla-get-hatchobjecttype o)) f (gr \"LINEAR\") h (gr \"LINEAR\")) (vla-put-hatchobjecttype f 0) (append r (list (vla-get-hatchobjecttype f) (bad 'vla-setpattern (list h 1 \"ANSI31\")) (vla-get-patternname h)))"))))

(test the-id-pairs-of-copied-objects-are-given
  (%with-fit-checks
    (is-fit '("(2 (T T -1 -1 -1) (nil nil -1 -1 -1))" "(2 nil)")
            "(setq c nil l (list (vla-addline ms (p 0 0 0) (p 1 0 0)) (vla-addcircle ms (p 1 2 0) 1.0)) r (vla-copyobjects doc (objs l) (vla-get-paperspace doc) 'c)) (cons (length (val r)) (if c (mapcar '(lambda (i) (list (= (vlax-get i 'Key) (vla-get-objectid (car l))) (= (vlax-get i 'Value) (vla-get-objectid (car (val r)))) (vlax-get i 'IsPrimary) (vlax-get i 'IsCloned) (vlax-get i 'IsOwnerXlated))) (vlax-safearray->list c)) (list c)))")))

(defparameter +smooth-curves+
  "(defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (defun el (c m n r a b) (entmakex (list '(0 . \"ELLIPSE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbEllipse\") (cons 10 c) (cons 11 m) (cons 210 n) (cons 40 r) (cons 41 a) (cons 42 b)))) (defun sp (fl deg k ps w) (entmakex (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") '(210 0.0 0.0 1.0) (cons 70 fl) (cons 71 deg) (cons 72 (length k)) (cons 73 (length ps)) '(74 . 0)) (mapcar '(lambda (x) (cons 40 x)) k) (if w (apply 'append (mapcar '(lambda (p x) (list (cons 10 p) (cons 41 x))) ps w)) (mapcar '(lambda (p) (cons 10 p)) ps))))) (setq z '(0.0 0.0 1.0) e1 (el '(1.0 2.0 0.0) '(4.0 0.0 0.0) z 0.5 0.0 (* 2 pi)) a1 (el '(1.0 2.0 0.0) '(4.0 0.0 0.0) z 0.5 5.0 8.0) kn '(0.0 0.0 0.0 0.0 1.0 2.5 2.5 2.5 2.5) ps '((0.0 0.0 0.0) (2.0 3.0 0.0) (5.0 4.0 0.0) (7.0 1.0 0.0) (9.0 2.0 0.0)) s1 (sp 8 3 kn ps nil) s2 (sp 8 2 '(1.0 1.0 1.0 2.0 3.0 4.0 4.0 4.0) ps nil) s3 (sp 12 3 kn ps '(1.0 2.0 1.0 0.5 1.0)) s4 (sp 0 3 '(0.0 0.0 0.0 0.0 1.0 1.0 1.0 1.0) '((0.0 0.0 0.0) (2.0 3.0 1.0) (5.0 4.0 3.0) (7.0 1.0 -2.0)) nil) s5 (sp 8 3 '(0.0 0.0 0.0 0.0 1.0 2.0 2.0 2.0 2.0) '((0.0 0.0 0.0) (4.0 0.0 0.0) (6.0 5.0 0.0) (-2.0 4.0 0.0) (0.0 0.0 0.0)) nil)) "
  "AutoLISP: RD rounds; E1 is an ellipse, A1 an arc of it, S1 a cubic, S2 a quadratic, S3 a
rational spline, S4 one in no plane, S5 one that ends where it begins.")

(defmacro %with-smooth-curves (&body body)
  `(%with-activex-checks (dialect)
     (flet ((is-curve (expected source)
              (is-print expected (concatenate 'string +smooth-curves+ source))))
       ,@body)))

(test vlax-curve-of-an-ellipse
  (%with-smooth-curves
    (is-curve "((0.0 6.283 T T T) (5.0 8.0 nil T T) (5.0 7.283 nil T T))"
              "(mapcar '(lambda (e) (list (rd (vlax-curve-getstartparam e)) (rd (vlax-curve-getendparam e)) (vlax-curve-isclosed e) (vlax-curve-isperiodic e) (vlax-curve-isplanar e))) (list e1 a1 (el '(1.0 2.0 0.0) '(4.0 1.0 0.0) z 0.5 5.0 1.0)))")
    (is-curve "((-0.236 3.902 0.0) (-3.804 -0.618 0.0) (1.236 -1.902 0.0) 6.085 (4.98 1.8 0.0))"
              "(setq u (* 0.6 pi)) (mapcar 'rd (list (vlax-curve-getpointatparam e1 u) (vlax-curve-getfirstderiv e1 u) (vlax-curve-getsecondderiv e1 u) (vlax-curve-getdistatparam e1 u) (vlax-curve-getpointatparam e1 -0.1)))")
    (is-curve "(19.377 19.377 0.0 25.133 9.132 11.436)"
              "(mapcar 'rd (list (vlax-curve-getdistatparam e1 (vlax-curve-getendparam e1)) (vlax-curve-getdistatparam e1 9.0) (vlax-curve-getdistatparam e1 -1.0) (vlax-curve-getarea e1) (vlax-curve-getdistatparam a1 8.0) (vlax-curve-getarea a1)))")
    ;; a distance past the end goes round; BricsCAD counts the turns of an arc
    (is-curve '("(3.142 -0.05 0.05 1.128 4.974 8.025 8.91)" "(3.142 -0.05 0.05 1.128 4.974 8.025 40.326)")
              "(setq l (vlax-curve-getdistatparam e1 (* 2 pi)) m (vlax-curve-getdistatparam a1 8.0)) (append (mapcar '(lambda (d) (rd (vlax-curve-getparamatdist e1 d))) (list (/ l 2) -0.1 (+ l 0.1) (+ l 100.0))) (mapcar '(lambda (d) (rd (vlax-curve-getparamatdist a1 d))) (list -0.1 (+ m 0.1) (+ m 100.0))))")
    ;; on the curve or not
    (is-curve '("(1.885 1.885 nil nil 0.0 8.0)" "(1.885 nil nil nil 0.0 8.0)")
              "(setq q (vlax-curve-getpointatparam e1 (* 0.6 pi))) (defun up (d) (list (car q) (cadr q) d)) (mapcar 'rd (list (vlax-curve-getparamatpoint e1 q) (vlax-curve-getparamatpoint e1 (up 1e-7)) (vlax-curve-getparamatpoint e1 (up 1e-6)) (vlax-curve-getdistatpoint e1 (up 0.1)) (vlax-curve-getparamatpoint e1 '(5.0 2.0 0.0)) (vlax-curve-getparamatpoint a1 (vlax-curve-getendpoint a1))))")
    (is-curve "((0.008 0.062 0.0) (1.0 4.0 0.0) (2.2 3.908 0.0) (-0.278 3.895 0.0) (2.135 0.082 0.0) (0.008 0.062 0.0))"
              "(mapcar 'rd (list (vlax-curve-getclosestpointto e1 '(0.0 0.0 0.0)) (vlax-curve-getclosestpointto e1 '(1.0 2.0 0.0)) (vlax-curve-getclosestpointto e1 '(3.0 9.0 5.0)) (vlax-curve-getclosestpointtoprojection e1 '(3.0 9.0 5.0) '(1.0 0.0 1.0)) (vlax-curve-getclosestpointto a1 '(0.0 0.0 0.0)) (vlax-curve-getclosestpointto a1 '(0.0 0.0 0.0) t)))")
    (is-curve "((1.938 3.244 2.067) 20.106 (0.0 -1.28 0.96) 7.283)"
              "(setq e (el '(1.0 2.0 3.0) '(4.0 0.0 0.0) '(0.0 0.6 0.8) 0.4 0.0 (* 2 pi))) (mapcar 'rd (list (vlax-curve-getclosestpointto e '(2.0 2.5 0.0)) (vlax-curve-getarea e) (vlax-curve-getfirstderiv e pi) (vla-get-endparameter (vlax-ename->vla-object (el '(1.0 2.0 0.0) '(4.0 1.0 0.0) z 0.5 5.0 1.0)))))")))

(test vlax-curve-of-a-spline
  (%with-smooth-curves
    (is-curve "((0.0 2.5 nil nil T) (1.0 4.0 nil nil T) (0.0 1.0 nil nil nil) (0.0 2.0 T nil T))"
              "(mapcar '(lambda (e) (list (vlax-curve-getstartparam e) (vlax-curve-getendparam e) (vlax-curve-isclosed e) (vlax-curve-isperiodic e) (vlax-curve-isplanar e))) (list s1 s2 s4 s5))")
    (is-curve "((3.42 3.189 0.0) (3.48 0.608 0.0) (-1.92 -6.78 0.0) (207.157 629.843 0.0) (-0.625 -0.98 0.0) (2.828 3.17 0.0) (2.016 2.106 0.954))"
              "(mapcar 'rd (list (vlax-curve-getpointatparam s1 0.75) (vlax-curve-getfirstderiv s1 0.75) (vlax-curve-getsecondderiv s1 0.75) (vlax-curve-getpointatparam s1 9.5) (vlax-curve-getpointatparam s1 -0.1) (vlax-curve-getpointatparam s3 0.75) (vlax-curve-getpointatparam s4 0.3)))")
    ;; the true lengths: those of the products are 1e-5 of them longer
    (is-curve "(10.7445 4.7857 10.7445 0.0 11.348 10.7299)"
              "(mapcar '(lambda (x) (atof (rtos x 2 4))) (list (vlax-curve-getdistatparam s1 2.5) (vlax-curve-getdistatparam s1 0.75) (vlax-curve-getdistatparam s1 9.0) (vlax-curve-getdistatparam s1 -1.0) (vlax-curve-getdistatparam s2 4.0) (vlax-curve-getdistatparam s3 2.5)))")
    ;; past the ends AutoCAD answers 0, whatever the first parameter
    (is-curve '("(1.0 4.0 0.0 0.0 (-4.5 -8.5 0.0))" "(1.0 4.0 0.986 4.022 (9.089 2.046 0.0))")
              "(setq l (vlax-curve-getdistatparam s2 4.0)) (mapcar 'rd (list (vlax-curve-getparamatdist s2 0.0) (vlax-curve-getparamatdist s2 l) (vlax-curve-getparamatdist s2 -0.1) (vlax-curve-getparamatdist s2 (+ l 0.1)) (vlax-curve-getpointatdist s2 (+ l 0.1))))")
    (is-curve "(T T T)"
              "(mapcar '(lambda (u) (equal u (vlax-curve-getparamatdist s1 (vlax-curve-getdistatparam s1 u)) 1e-9)) '(0.3 1.0 2.2))")
    (is-curve "((1.304 1.731 0.0) (1.388 1.824 0.0) (9.0 2.0 0.0) (1.953 2.063 0.931) (3.119 2.651 1.228) (-0.543 2.106 0.0))"
              "(mapcar 'rd (list (vlax-curve-getclosestpointto s1 '(1.0 2.0 0.0)) (vlax-curve-getclosestpointtoprojection s1 '(1.0 2.0 0.0) '(1.0 0.0 1.0)) (vlax-curve-getclosestpointto s1 '(20.0 3.0 0.0) t) (vlax-curve-getclosestpointto s4 '(2.0 2.5 0.0)) (vlax-curve-getclosestpointtoprojection s4 '(2.0 2.5 0.0) '(1.0 0.0 1.0)) (vlax-curve-getclosestpointto s5 '(1.0 2.0 0.0))))")
    (is-curve '("(10.898 12.125 nil 14.55 11.063 12.435 14.55 ERR T)" "(10.898 12.125 nil 14.55 10.898 12.125 14.55 0.0 T)")
              "(defun ar (e / r) (setq r (vl-catch-all-apply 'vla-get-area (list (vlax-ename->vla-object e)))) (if (vl-catch-all-error-p r) 'err (rd r))) (append (mapcar '(lambda (e) (rd (vlax-curve-getarea e))) (list s1 s2 s4 s5)) (mapcar 'ar (list s1 s2 s5 s4)) (list (= :vlax-true (vla-get-closed (vlax-ename->vla-object s5)))))")))

(test a-point-off-a-curve-is-the-origin-for-bricscad
  ;; probe curve-spline-off-point: only an end of the curve that is at (0 0 0) answers
  (%with-smooth-curves
    (is-curve '("(nil nil nil nil nil nil nil nil)" "(0.0 1.0 nil 0.0 nil 9.22 nil 2.0)")
              "(defun off (e) (rd (vlax-curve-getparamatpoint e '(50.0 50.0 5.0)))) (defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b)))) (defun lw (l) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) '(70 . 0)) (mapcar '(lambda (p) (cons 10 p)) l)))) (mapcar 'off (list s1 s2 (sp 8 3 kn (cons '(1.0 1.0 0.0) (cdr ps)) nil) (ln '(0.0 0.0 0.0) '(9.0 2.0 0.0)) (ln '(1.0 1.0 0.0) '(9.0 2.0 0.0)) (ln '(9.0 2.0 0.0) '(0.0 0.0 0.0)) (lw '((9.0 2.0) (0.0 0.0) (-5.0 1.0))) (lw '((9.0 2.0) (5.0 0.0) (0.0 0.0)))))")))

;;; --- PEDIT (probe-pedit-curves.lsp, -2.lsp and -3.lsp) -------------------------------------------

(defparameter +pedit-helpers+
  "(setq w1 '((0.0 0.0 1.0 2.0 0.5) (10.0 0.0 3.0 4.0 0.0) (14.0 8.0 5.0 6.0 0.0) (2.0 9.0 7.0 8.0 0.25)) w0 (mapcar '(lambda (v) (list (car v) (cadr v) 0.0 0.0 0.0)) w1)) (defun lw (f l) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) (cons 70 f)) (apply 'append (mapcar '(lambda (v) (list (list 10 (car v) (cadr v)) (cons 40 (nth 2 v)) (cons 41 (nth 3 v)) (cons 42 (nth 4 v)))) l))))) (defun old (f l) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v l (entmake (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) 0.0) (cons 40 (nth 2 v)) (cons 41 (nth 3 v)) (cons 42 (nth 4 v)) '(70 . 0)))) (entmake '((0 . \"SEQEND\"))) (entlast)) (defun ln (a b) (entmakex (list '(0 . \"LINE\") (cons 10 a) (cons 11 b)))) (defun pe (e l) (apply 'command (append (list \"_.PEDIT\" e) l (list \"\"))) e) (defun k (c d) (cdr (assoc c d))) (defun ve (e / d r) (setq d (entget e)) (if (= (k 0 d) \"LWPOLYLINE\") (foreach g d (cond ((= 10 (car g)) (setq r (cons (list (caddr g) (cadr g)) r))) ((member (car g) '(40 41 42)) (setq r (cons (cons (cdr g) (car r)) (cdr r)))))) (progn (setq e (entnext e)) (while (= \"VERTEX\" (k 0 (setq d (entget e)))) (setq r (cons (list (k 70 d) (k 42 d) (k 41 d) (k 40 d) (cadr (k 10 d)) (car (k 10 d))) r) e (entnext e))))) (rd (reverse (mapcar 'reverse r)))) (defun he (e / d) (setq d (entget e)) (rd (list (k 0 d) (k 70 d) (k 75 d) (k 43 d)))) (setvar \"SPLINESEGS\" 2) (setvar \"SPLINETYPE\" 6) (setvar \"PLINETYPE\" 2) "
  "AutoLISP: W1 and W0 vertices (X Y START END BULGE); LW and OLD make a light and a 2D polyline
of them; PE edits one; VE its vertices, with the flags of a VERTEX; HE its groups 0, 70, 75, 43.")

(defmacro %with-pedit-checks (&body body)
  `(%with-activex-checks (dialect)
     (flet ((is-pedit (expected source)
              (is-print expected (concatenate 'string +creation-helpers+ +part-helpers+ +fit-helpers+
                                              +pedit-helpers+ source))))
       ,@body)))

(test pedit-fits-a-curve-and-takes-it-away
  (%with-pedit-checks
    (is-pedit '("((\"POLYLINE\" 2 0 nil) (\"LWPOLYLINE\" 0 nil 0.0) T)"
                "((\"POLYLINE\" 2 0 nil) (\"POLYLINE\" 0 0 nil) T)")
              "(setq e (lw 0 w0) h (k 5 (entget e)) a (he (pe e '(\"_F\"))) b (he (pe e '(\"_D\")))) (list a b (= h (k 5 (entget e))))")
    ;; the widths change along the two arcs
    (is-pedit "((0.0 0.0 1.0 1.509 0.148 0) (5.101 -1.544 1.509 2.0 0.154 1) (10.0 0.0 3.0 3.576 0.125 0))"
              "(setq v (ve (pe (lw 0 w1) '(\"_F\")))) (list (car v) (cadr v) (caddr v))")
    (is-pedit "((0.0 0.0 1.0 2.0 0.0 16) (0.0 0.0 1.0 4.758 0.0 8) (9.25 4.125 4.758 8.0 0.0 8) (2.0 9.0 8.0 8.0 0.0 8) (10.0 0.0 3.0 4.0 0.0 16) (14.0 8.0 5.0 6.0 0.0 16) (2.0 9.0 7.0 8.0 0.0 16))"
              "(ve (pe (old 0 w1) '(\"_S\")))")
    ;; BricsCAD: the first vertex ends as wide as the curve did
    (is-pedit '("((\"LWPOLYLINE\" 0 nil nil) (0.0 0.0 1.0 2.0 0.0))" "((\"POLYLINE\" 0 6 nil) (0.0 0.0 1.0 8.0 0.0 0))")
              "(setq e (pe (old 0 w1) '(\"_S\" \"_D\"))) (list (he e) (car (ve e)))")
    ;; PLINETYPE 0: no light one; SPLINETYPE 5: quadratic
    (is-pedit "((\"POLYLINE\" 0 0 nil) (\"POLYLINE\" 4 5 nil))"
              "(setvar \"PLINETYPE\" 0) (setvar \"SPLINETYPE\" 5) (list (he (pe (lw 0 w0) '(\"_F\" \"_D\"))) (he (pe (lw 0 w0) '(\"_S\"))))")
    ;; two points: no spline; without a curve, no arc stays
    (is-pedit "((\"LWPOLYLINE\" 0 nil 0.0) (\"LWPOLYLINE\" 0 nil nil) (0.0 0.0 1.0 2.0 0.0))"
              "(setq e (pe (lw 0 w1) '(\"_D\"))) (list (he (pe (lw 0 (list (car w0) (cadr w0))) '(\"_S\"))) (he e) (car (ve e)))")
    ;; closed and open again: the curve follows
    (is-pedit "((5 12) (4 7) (3 8) (2 7))"
              "(setq e (lw 1 w0)) (mapcar '(lambda (l) (pe e l) (list (k 70 (entget e)) (length (ve e)))) '((\"_S\") (\"_O\") (\"_F\" \"_C\") (\"_O\")))")
    ;; what was made since still comes after, and U undoes it all
    (is-pedit "(\"POLYLINE\" \"POINT\" \"LWPOLYLINE\" \"POINT\")"
              "(setq e (lw 0 w0)) (vla-addpoint ms (p 1 1 0)) (command \"_.PEDIT\" e \"_F\" \"\") (setq f e) (while (/= \"SEQEND\" (k 0 (entget f))) (setq f (entnext f))) (setq a (k 0 (entget e)) b (k 0 (entget (entnext f)))) (command \"_.U\") (list a b (k 0 (entget e)) (k 0 (entget (entnext e))))")))

(test pedit-closes-widens-and-reverses
  (%with-pedit-checks
    ;; the closing arc goes on with the arc before it
    (is-pedit "((\"LWPOLYLINE\" 129 nil 0.25) (10.0 0.0 0.25 0.25 -0.5) (0.0 0.0 0.25 0.25 -0.46))"
              "(setq e (lw 0 (cons (list 0.0 0.0 1.0 2.0 0.5) (cdr w0)))) (pe e '(\"_L\" \"_ON\" \"_R\" \"_W\" 0.25 \"_C\")) (setq v (ve e)) (list (he e) (nth 2 v) (nth 3 v))")
    (is-pedit '("((2.0 9.0 6.0 5.0 0.0) (14.0 8.0 4.0 3.0 0.0) (10.0 0.0 2.0 1.0 -0.5) (0.0 0.0 8.0 7.0 0.25))"
                "((2.0 9.0 6.0 5.0 0.0) (14.0 8.0 4.0 3.0 0.0) (10.0 0.0 2.0 1.0 -0.5) (0.0 0.0 8.0 7.0 -0.25))")
              "(ve (pe (lw 0 w1) '(\"_R\")))")
    ;; BricsCAD turns the closed curve itself round
    (is-pedit '("((2.0 9.0 6.0 5.411 -0.206 0) (-0.951 3.968 7.584 7.0 -0.157 1))"
                "((-0.951 3.968 7.584 7.0 -0.157 1) (0.0 0.0 8.0 7.584 -0.231 0))")
              "(setq v (ve (pe (old 1 w1) '(\"_F\" \"_R\")))) (list (car v) (last v))")
    (is-pedit '("((2.0 9.0 0.0 0.0 0.0 16) (11.333 6.833 0.0 0.0 0.0 8))" "((2.0 9.0 0.0 0.0 0.0 16) (5.125 0.354 0.0 0.0 0.0 8))")
              "(setq v (ve (pe (old 1 w0) '(\"_S\" \"_R\")))) (list (car v) (cadr v))")
    ;; in space
    (is-pedit "((2.0 9.0 32) (0.0 0.0 32) (\"POLYLINE\" 9 0 nil))"
              "(setq o (vla-add3dpoly ms (pts '(0.0 0.0 0.0 10.0 0.0 1.0 14.0 8.0 2.0 2.0 9.0 3.0))) e (vlax-vla-object->ename o)) (pe e '(\"_R\" \"_S\" \"_D\" \"_C\")) (setq v (mapcar '(lambda (x) (list (car x) (cadr x) (last x))) (ve e))) (list (car v) (last v) (he e))")))

(test pedit-joins
  (%with-pedit-checks
    (is-pedit '("((-5.0 9.0 1.0 2.0 0.0) (0.0 0.0 1.0 2.0 0.5) (2.0 9.0 7.0 8.0 0.0) 6 nil nil)"
                "((-5.0 9.0 0.0 0.0 0.0) (0.0 0.0 1.0 2.0 0.5) (2.0 9.0 7.0 8.0 0.0) 6 nil nil)")
              "(setq a (ln '(-5.0 9.0 0.0) '(0.0 0.0 0.0)) b (ln '(0.0 20.0 0.0) '(2.0 9.0 0.0)) v (ve (pe (lw 0 w1) (list \"_J\" a b \"\")))) (list (car v) (cadr v) (nth 4 v) (length v) (entget a) (entget b))")
    ;; an arc from its end, another polyline the other way round
    (is-pedit "((2.0 9.0 0.0 0.0 -1.0) (2.0 13.0 0.0 0.0 0.0) (2.0 9.0 0.5 0.4 -0.6) (1.0 15.0 0.2 0.1 -0.3))"
              "(setq a (entmakex '((0 . \"ARC\") (10 2.0 11.0 0.0) (40 . 2.0) (50 . 1.57079632679490) (51 . 4.71238898038469))) b (lw 0 '((0.0 20.0 0.1 0.2 0.3) (1.0 15.0 0.4 0.5 0.6) (2.0 9.0 0.7 0.8 0.9))) v (ve (pe (lw 0 w0) (list \"_J\" a \"\"))) w (ve (pe (lw 0 w0) (list \"_J\" b \"\")))) (list (nth 3 v) (nth 4 v) (nth 3 w) (nth 4 w))")
    ;; back to the first point: closed. Apart, or at another height: not joined
    (is-pedit "((\"LWPOLYLINE\" 1 nil 0.0) 4 4 T T)"
              "(setq e (pe (lw 0 w0) (list \"_J\" (ln '(2.0 9.0 0.0) '(0.0 0.0 0.0)) \"\")) a (ln '(2.0 9.0001 0.0) '(0.0 20.0 0.0)) b (ln '(2.0 9.0 0.0) '(0.0 20.0 1.0))) (list (he e) (length (ve e)) (length (ve (pe (lw 0 w0) (list \"_J\" a b \"\")))) (null (null (entget a))) (null (null (entget b))))")
    ;; the curve goes away; in space, only on BricsCAD
    (is-pedit '("((\"LWPOLYLINE\" 0 nil 0.0) 5 4)" "((\"LWPOLYLINE\" 0 nil 0.0) 5 5)")
              "(defun l3 (z) (ln (list 2.0 9.0 z) '(0.0 20.0 0.0))) (setq e (pe (lw 0 w0) (list \"_S\" \"_J\" (l3 0.0) \"\")) f (vlax-vla-object->ename (vla-add3dpoly ms (pts '(0.0 0.0 0.0 10.0 0.0 1.0 14.0 8.0 2.0 2.0 9.0 3.0))))) (list (he e) (length (ve e)) (length (ve (pe f (list \"_J\" (l3 3.0) \"\")))))")))

(test pedit-makes-a-polyline-of-a-line-or-an-arc
  (%with-pedit-checks
    (is-pedit "((\"LWPOLYLINE\" 0 nil 0.5) 3 nil ((5.0 0.0 0.0 0.0 0.394) (0.354 4.987 0.0 0.0 0.0)) \"LINE\" \"LWPOLYLINE\")"
              "(setvar \"PEDITACCEPT\" 0) (setq a (entmakex '((0 . \"LINE\") (62 . 3) (10 0.0 0.0 0.0) (11 5.0 1.0 0.0)))) (pe a '(\"_Y\" \"_W\" 0.5)) (setq r (list (he (entlast)) (k 62 (entget (entlast))) (entget a))) (pe (entmakex '((0 . \"ARC\") (10 0.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5))) '(\"_Y\")) (setq r (append r (list (ve (entlast))))) (setq a (ln '(0.0 0.0 0.0) '(5.0 1.0 0.0))) (command \"_.PEDIT\" a \"_N\") (setq r (append r (list (k 0 (entget a))))) (setvar \"PEDITACCEPT\" 1) (pe a '(\"_W\" 0.5)) (setvar \"PEDITACCEPT\" 0) (append r (list (k 0 (entget (entlast)))))")))

(test a-vertex-has-the-widths-of-its-polyline-on-autocad
  (%with-pedit-checks
    (is-pedit '("((0.25 0.75) (1.0 2.0) (0.0 nil nil))" "((0.0 0.0) (1.0 2.0) (0.0 nil nil))")
              "(entmake '((0 . \"POLYLINE\") (66 . 1) (40 . 0.25) (41 . 0.75) (10 0.0 0.0 0.0))) (entmake '((0 . \"VERTEX\") (10 0.0 0.0 0.0))) (entmake '((0 . \"VERTEX\") (10 1.0 0.0 0.0) (40 . 1.0) (41 . 2.0))) (entmake '((0 . \"SEQEND\"))) (setq v (ve (entlast))) (defun wd (x) (list (caddr x) (nth 3 x))) (list (wd (car v)) (wd (cadr v)) (list (nth 3 (he (lw 0 w0))) (nth 3 (he (lw 0 w1))) (nth 2 (he (lw 0 w1)))))")))

(test entmake-fills-in-the-groups-that-are-not-given
  ;; probe-entmake-required.lsp
  (%with-pedit-checks
    (is-pedit "(T (1 0 (0.0 0.0 0.0)) 3)"
              "(setq a (entmake '((0 . \"POLYLINE\")))) (foreach x '(0.0 1.0 2.0) (entmake (list '(0 . \"VERTEX\") (list 10 x 0.0 0.0)))) (entmake '((0 . \"SEQEND\"))) (setq e (entlast) d (entget e)) (list (null (null a)) (list (k 66 d) (k 70 d) (k 10 d)) (length (ve e)))")
    (is-pedit "((1 0 (3.0 1.0)) (2.5 \"\") (0.0 6.283))"
              "(setvar \"TEXTSIZE\" 2.5) (defun mk (l) (entget (entmakex l))) (setq a (mk '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 2) (10 3.0 1.0))) b (mk '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\"))) c (mk '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 2.0 0.0 0.0) (40 . 0.5)))) (rd (list (list (k 90 a) (k 70 a) (k 10 a)) (list (k 40 b) (k 1 b)) (list (k 41 c) (k 42 c))))")
    (is-pedit '("(nil nil nil)" "(T T nil)")
              "(mapcar '(lambda (l) (not (null (entmake l)))) '(((0 . \"POINT\")) ((0 . \"3DFACE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 1.0 1.0 0.0)) ((0 . \"LINE\") (10 0.0 0.0 0.0))))")))
(defparameter +block-helpers+
  "(foreach v '((\"DIMZIN\" 8) (\"DIMDSEP\" \".\") (\"DIMTIH\" 0) (\"DIMTOH\" 0) (\"DIMTOFL\" 1) (\"DIMATFIT\" 3) (\"DIMTMOVE\" 0) (\"DIMCEN\" 2.5)) (setvar (car v) (cadr v))) (defun gs (e l) (setq e (entget e)) (mapcar '(lambda (k) (rd (cdr (assoc k e)))) l)) (defun tc (s) (apply 'strcat (mapcar '(lambda (c) (if (> c 127) (strcat \"#\" (itoa c)) (chr c))) (vl-string->list s)))) (defun gx (e l) (mapcar '(lambda (x) (if (= (type x) 'STR) (tc x) x)) (gs e l))) (defun bk (d / e r k) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" (cdr (assoc 2 (entget (vlax-vla-object->ename d)))))))) (while e (setq k (cdr (assoc 0 (entget e))) r (cons (cons k (gx e (cond ((= k \"LINE\") '(10 11)) ((= k \"ARC\") '(40 50 51)) ((= k \"SOLID\") '(12)) ((= k \"MTEXT\") '(10 1 42 43)) (t '(8 10))))) r) e (entnext e))) (reverse r)) "
  "AutoLISP: metric dimensions, and BK, what is in the block of one: the kinds, and the points of
each thing, rounded.")

(test the-block-of-a-dimension-is-laid-out
  ;; probes/sunset/probe-dimension-points.lsp and -2
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +block-helpers+ source))))
      ;; no room for the arrows between the extension lines
      (is-in '("((\"LINE\" (0.0 0.625 0.0) (0.0 11.25 0.0)) (\"LINE\" (4.0 0.625 0.0) (4.0 11.25 0.0)) (\"LINE\" (-2.5 10.0 0.0) (-5.0 10.0 0.0)) (\"LINE\" (6.5 10.0 0.0) (9.0 10.0 0.0)) (\"LINE\" (0.0 10.0 0.0) (4.0 10.0 0.0)) (\"SOLID\" (0.0 10.0 0.0)) (\"SOLID\" (4.0 10.0 0.0)) (\"MTEXT\" (2.0 11.875 0.0) \"4\" 1.729 2.5) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (4.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (4.0 10.0 0.0)))"
                 "((\"LINE\" (0.0 0.625 0.0) (0.0 11.25 0.0)) (\"LINE\" (4.0 0.625 0.0) (4.0 11.25 0.0)) (\"LINE\" (0.0 10.0 0.0) (4.0 10.0 0.0)) (\"LINE\" (-2.5 10.0 0.0) (-5.0 10.0 0.0)) (\"LINE\" (6.5 10.0 0.0) (9.0 10.0 0.0)) (\"SOLID\" (0.0 10.0 0.0)) (\"SOLID\" (4.0 10.0 0.0)) (\"MTEXT\" (2.0 11.875 0.0) \"4\" 1.729 2.5) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (4.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (4.0 10.0 0.0)))")
             "(bk (vla-adddimaligned ms (p 0 0 0) (p 4 0 0) (p 2 10 0)))")
      ;; a radius, a diameter
      (is-in '("(((\"LINE\" (33.608 0.0 0.0) (22.5 0.0 0.0)) (\"MTEXT\" (30.0 1.901 0.0) \"R20\" 5.965 2.553) (\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0)) (\"SOLID\" (20.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (20.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0))) ((\"LINE\" (10.526 14.034 0.0) (4.5 6.0 0.0)) (\"LINE\" (-4.5 -6.0 0.0) (-6.0 -8.0 0.0)) (\"MTEXT\" (6.686 12.2 0.0) \"\\\\U+220510\" 6.293 2.693) (\"LINE\" (-3.0 -4.0 0.0) (3.0 4.0 0.0)) (\"SOLID\" (-3.0 -4.0 0.0)) (\"SOLID\" (3.0 4.0 0.0)) (\"POINT\" \"Defpoints\" (3.0 4.0 0.0)) (\"POINT\" \"Defpoints\" (-3.0 -4.0 0.0))))"
                 "(((\"LINE\" (22.5 0.0 0.0) (33.608 0.0 0.0)) (\"MTEXT\" (30.0 1.901 0.0) \"R20\" 5.965 2.553) (\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0)) (\"SOLID\" (20.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (20.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0))) ((\"LINE\" (4.5 6.0 0.0) (10.526 14.034 0.0)) (\"LINE\" (-4.5 -6.0 0.0) (-6.0 -8.0 0.0)) (\"MTEXT\" (6.686 12.2 0.0) \"%%c10\" 6.293 2.693) (\"LINE\" (-3.0 -4.0 0.0) (3.0 4.0 0.0)) (\"SOLID\" (-3.0 -4.0 0.0)) (\"SOLID\" (3.0 4.0 0.0)) (\"POINT\" \"Defpoints\" (3.0 4.0 0.0)) (\"POINT\" \"Defpoints\" (-3.0 -4.0 0.0))))")
             "(list (bk (vla-adddimradial ms (p 0 0 0) (p 20 0 0) 10.0)) (bk (vla-adddimdiametric ms (p 3 4 0) (p -3 -4 0) 3.0)))")
      ;; angles
      (is-in '("(((\"ARC\" 28.284 0.088 1.482) (\"SOLID\" (28.284 0.0 0.0)) (\"SOLID\" (0.0 28.284 0.0)) (\"MTEXT\" (21.345 21.345 0.0) \"90\\\\U+00B0\" 4.904 2.553) (\"POINT\" \"Defpoints\" (24.495 14.142 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (30.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 30.0 0.0))) ((\"LINE\" (29.375 0.0 0.0) (5.821 0.0 0.0)) (\"LINE\" (0.0 29.375 0.0) (0.0 5.821 0.0)) (\"ARC\" 7.071 5.572 5.928) (\"ARC\" 7.071 1.926 2.282) (\"ARC\" 7.071 0.0 1.571) (\"SOLID\" (7.071 0.0 0.0)) (\"SOLID\" (0.0 7.071 0.0)) (\"MTEXT\" (6.345 6.345 0.0) \"90\\\\U+00B0\" 4.904 2.553) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (30.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 30.0 0.0)) (\"POINT\" \"Defpoints\" (6.124 3.536 0.0))))"
                 "(((\"ARC\" 28.284 0.088 1.482) (\"SOLID\" (28.284 0.0 0.0)) (\"SOLID\" (0.0 28.284 0.0)) (\"MTEXT\" (21.345 21.345 0.0) \"90%%d\" 4.904 2.553) (\"POINT\" \"Defpoints\" (24.495 14.142 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (30.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 30.0 0.0))) ((\"LINE\" (29.375 0.0 0.0) (5.821 0.0 0.0)) (\"LINE\" (0.0 29.375 0.0) (0.0 5.821 0.0)) (\"ARC\" 7.071 5.572 5.928) (\"ARC\" 7.071 1.926 2.282) (\"ARC\" 7.071 0.0 1.571) (\"SOLID\" (7.071 0.0 0.0)) (\"SOLID\" (0.0 7.071 0.0)) (\"MTEXT\" (6.345 6.345 0.0) \"90%%d\" 4.904 2.553) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (30.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 30.0 0.0)) (\"POINT\" \"Defpoints\" (6.124 3.536 0.0))))")
             "(list (bk (vla-adddimangular ms (p 0 0 0) (p 30 0 0) (p 0 30 0) (p 20 20 0))) (bk (vla-adddim3pointangular ms (p 0 0 0) (p 30 0 0) (p 0 30 0) (p 5 5 0))))")
      ;; an arc, an ordinate
      (is-in '("(((\"LINE\" (30.625 0.0 0.0) (36.605 0.0 0.0)) (\"LINE\" (0.0 30.625 0.0) (0.0 36.605 0.0)) (\"ARC\" 35.355 0.071 1.5) (\"SOLID\" (35.355 0.0 0.0)) (\"SOLID\" (0.0 35.355 0.0)) (\"MTEXT\" (26.329 26.329 0.0) \"47.12\" 8.511 2.51) (\"ARC\" 2.008 5.498 2.356) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (30.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 30.0 0.0)) (\"POINT\" \"Defpoints\" (30.619 17.678 0.0))) ((\"LINE\" (5.0 6.625 0.0) (5.0 22.283 0.0)) (\"MTEXT\" (3.104 21.454 0.0) \"5\" 1.658 2.543) (\"POINT\" \"Defpoints\" (5.0 6.0 0.0)) (\"POINT\" \"Defpoints\" (5.0 20.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0))))"
                 "(((\"LINE\" (30.625 0.0 0.0) (36.605 0.0 0.0)) (\"LINE\" (0.0 30.625 0.0) (0.0 36.605 0.0)) (\"ARC\" 35.355 0.071 1.5) (\"SOLID\" (35.355 0.0 0.0)) (\"SOLID\" (0.0 35.355 0.0)) (\"MTEXT\" (26.329 26.329 0.0) \"47.12\" 8.511 2.51) (\"ARC\" 2.73 0.024 1.546) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (30.0 0.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 30.0 0.0)) (\"POINT\" \"Defpoints\" (30.619 17.678 0.0))) ((\"LINE\" (5.0 6.625 0.0) (5.0 22.283 0.0)) (\"MTEXT\" (3.104 21.454 0.0) \"5\" 1.658 2.543) (\"POINT\" \"Defpoints\" (5.0 6.0 0.0)) (\"POINT\" \"Defpoints\" (5.0 20.0 0.0)) (\"POINT\" \"Defpoints\" (0.0 0.0 0.0))))")
             "(list (bk (vla-adddimarc ms (p 0 0 0) (p 30 0 0) (p 0 30 0) (p 25 25 0))) (bk (vla-adddimordinate ms (p 5 6 0) (p 5 20 0) :vlax-true)))")
      ;; the layers: that of the dimension, and Defpoints
      (is-in "(0 (\"DPL\" \"DPL\" \"DPL\" \"DPL\" \"DPL\" \"DPL\" \"Defpoints\" \"Defpoints\" \"Defpoints\"))"
             "(vla-add (vla-get-layers doc) \"DPL\") (setq o (vla-adddimaligned ms (p 0 0 0) (p 60 0 0) (p 0 10 0))) (vla-put-layer o \"DPL\") (list (cdr (assoc 70 (tblsearch \"LAYER\" \"DEFPOINTS\"))) (progn (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" (cdr (assoc 2 (en o)))))) r nil) (while e (setq r (cons (cdr (assoc 8 (entget e))) r) e (entnext e))) (reverse r)))")
      ;; tolerances in their own height, and what an ordinate has not
      (is-in '("((\"MTEXT\" (30.0 12.131 0.0) \"60{\\\\H1.25;\\\\S+0.1^-0.2;}\" 6.783 3.012) (nil nil nil W))"
                 "((\"MTEXT\" (30.0 12.131 0.0) \"60{\\\\H1.250000;\\\\S+0.1^-0.2;}\" 6.783 3.012) (NIL NIL NIL W))")
             "(setq o (vla-adddimaligned ms (p 0 0 0) (p 60 0 0) (p 0 10 0))) (vla-put-toleranceprecision o 1) (vla-put-toleranceheightscale o 0.5) (vla-put-toleranceupperlimit o 0.1) (vla-put-tolerancelowerlimit o 0.2) (vla-put-tolerancedisplay o 2) (list (assoc \"MTEXT\" (bk o)) (ro (vla-adddimordinate ms (p 5 6 0) (p 5 20 0) :vlax-true) '(\"TextInsideAlign\" \"TextOutsideAlign\" \"ForceLineInside\" \"TextInside\")))"))))

(test the-extents-of-an-mtext-are-measured
  ;; probes/sunset/probe-dimension-points.lsp and -2
  (%with-fit-checks
      ;; lines, percent codes, a height, a fraction
      (is-fit "((6.326 2.042) (4.453 5.366) (7.337 5.366) (3.502 2.154) (6.718 5.176) (4.315 4.719) (0.776 2.0))"
             "(defun tx (s w) (rd (mapcar '(lambda (k) (cdr (assoc k (entget (entmakex (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 0.0 0.0 0.0) '(40 . 2.0) (cons 41 w) (cons 1 s))))))) '(42 43)))) (mapcar '(lambda (x) (tx (car x) (cadr x))) '((\"R100\" 0.0) (\"one\\\\Ptwo\" 0.0) (\"two words\" 5.0) (\"%%c5\" 0.0) (\"\\\\H2x;big\" 0.0) (\"30\\\\S1^2;\" 0.0) (\" \" 0.0)))")))
(defparameter +multiline-helpers+
  "(defun sty (n l) (dictadd (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_MLINESTYLE\"))) n (entmakex (append (list '(0 . \"MLINESTYLE\") '(100 . \"AcDbMlineStyle\") (cons 2 n) '(70 . 0) '(3 . \"\") '(62 . 256) '(51 . 1.5708) '(52 . 1.5708) (cons 71 (length l))) (apply 'append (mapcar '(lambda (o) (list (cons 49 o) '(62 . 256) '(6 . \"BYLAYER\"))) l)))))) (defun fr (d / n r) (foreach x d (cond ((= 74 (car x)) (setq n T)) ((and n (= 41 (car x))) (setq n nil r (cons (rd (cdr x)) r))))) (reverse r)) (defun ml (l) (vla-addmline ms (pts l))) (defun sum (d) (list (cdr (assoc 2 d)) (= (type (cdr (assoc 340 d))) 'ENAME) (cdr (assoc 73 d)) (fr d))) (defun md (l / e) (setq e (entlast)) (apply 'command (cons \"_.MLINE\" l)) (if (not (equal e (entlast))) (sum (entget (entlast))))) (foreach v '((\"CMLSCALE\" 1.0) (\"CMLJUST\" 0)) (setvar (car v) (cadr v))) (sty \"Mix\" '(-1.0 2.0 0.5)) "
  "AutoLISP: STY a multiline style with its lines at some distances, FR the distances in an MLINE, SUM
its style and them, ML and MD a new one, by AddMLine and by the command; the style Mix.")

(test multilines-are-drawn-in-their-style
  ;; probes/sunset/probe-multiline-styles.lsp, -2 and -3
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +multiline-helpers+ source))))
      ;; the lines from the highest to the lowest, whatever the order in the style
      (is-in '("(\"MIX\" \"MIX\" \"MIX\" ((\"MIX\" T 3 (0.0 -1.5 -3.0 0.0 -1.5 -3.0)) (\"MIX\" T 3 (2.0 0.5 -1.0 2.0 0.5 -1.0)) (\"MIX\" T 3 (3.0 1.5 0.0 3.0 1.5 0.0))))"
                 "(\"Mix\" \"MIX\" \"Mix\" ((\"Mix\" T 3 (0.0 -1.5 -3.0 0.0 -1.5 -3.0)) (\"Mix\" T 3 (2.0 0.5 -1.0 2.0 0.5 -1.0)) (\"Mix\" T 3 (3.0 1.5 0.0 3.0 1.5 0.0))))")
             "(list (cdr (assoc 2 (cdr (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_MLINESTYLE\"))) \"mix\")))) (setvar \"CMLSTYLE\" \"MIX\") (getvar \"CMLSTYLE\") (mapcar '(lambda (j) (setvar \"CMLJUST\" j) (md '((0.0 0.0) (4.0 0.0) \"\"))) '(0 1 2)))")
      ;; no such style: an error
      (is-in '("(T \"MIX\")"
                 "(T \"Mix\")")
             "(setvar \"CMLSTYLE\" \"Mix\") (list (vl-catch-all-error-p (vl-catch-all-apply 'setvar '(\"CMLSTYLE\" \"NONE-SUCH\"))) (getvar \"CMLSTYLE\"))")
      ;; the options of the command
      (is-in '("((\"MIX\" T 3 (4.0 1.0 -2.0 4.0 1.0 -2.0)) \"MIX\" 1 2.0 nil)"
                 "((\"Mix\" T 3 (4.0 1.0 -2.0 4.0 1.0 -2.0)) \"Mix\" 1 2.0 NIL)")
             "(list (md '(\"_ST\" \"Mix\" \"_J\" \"_Z\" \"_S\" 2.0 (0.0 0.0) (4.0 0.0) (4.0 3.0) \"_U\" \"\")) (getvar \"CMLSTYLE\") (getvar \"CMLJUST\") (getvar \"CMLSCALE\") (md '((0.0 0.0) \"\")))")
      ;; AddMLine, then its properties
      (is-in '("((\"MIX\" T 3 (2.0 0.5 -1.0 2.0 0.5 -1.0)) \"MIX\" (2.0 0.5 -1.0 2.0 0.5 -1.0) (9.0 4.5 0.0 9.0 4.5 0.0))"
                 "((\"Mix\" T 0 (0.0 -1.5 -3.0 0.0 -1.5 -3.0)) \"Mix\" (9.0 4.5 0.0 9.0 4.5 0.0) (9.0 4.5 0.0 9.0 4.5 0.0))")
             "(setvar \"CMLSTYLE\" \"Mix\") (setq o (ml '(0.0 0.0 0.0 4.0 0.0 0.0)) r (list (vla-get-stylename o) (sum (en o)))) (vla-put-mlinescale o 3.0) (vla-put-justification o 2) (setq r (cons (fr (en o)) r)) (vla-put-coordinates o (pts '(0.0 0.0 0.0 0.0 5.0 0.0))) (reverse (cons (fr (en o)) r))")
      ;; the name in the style is not its key
      (is-in '("(T \"Outer\" \"OUTER\" (\"OUTER\" T 1 (0.7 0.7)))"
                 "(T \"Outer\" \"Other\" (\"Other\" T 0 (0.0 0.0)))")
             "(setq d (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_MLINESTYLE\"))) e (cdr (assoc -1 (dictsearch d \"MIX\")))) (dictremove d \"Mix\") (sty \"Other\" '(0.7)) (setq e (cdr (assoc -1 (dictsearch d \"Other\")))) (dictrename d \"Other\" \"Outer\") (list (vl-catch-all-error-p (vl-catch-all-apply 'setvar '(\"CMLSTYLE\" \"Other\"))) (setvar \"CMLSTYLE\" \"Outer\") (getvar \"CMLSTYLE\") (sum (en (ml '(0.0 0.0 0.0 4.0 0.0 0.0)))))"))))
(defparameter +ucs-helpers+
  "(defun nb (v) (mapcar 'getvar v)) (defun uc (l) (apply 'command (cons \"_.UCS\" l)) (rd (nb '(\"UCSNAME\" \"UCSORG\" \"UCSXDIR\" \"UCSYDIR\" \"WORLDUCS\")))) (defun gs (e) (mapcar '(lambda (g) (if (listp (cdr g)) (rd g) (list (car g) (rd (cdr g))))) (vl-remove-if-not '(lambda (g) (member (car g) '(0 10 11 38 50 210))) (entget e)))) (defun nw (l / e) (setq l0 (entlast)) (apply 'command l) (setq e l0 l nil) (while (setq e (if e (entnext e) (entnext))) (setq l (cons (gs e) l))) (reverse l)) (defun ln () (entmake '((0 . \"LINE\") (10 1.0 2.0 0.0) (11 4.0 6.0 5.0))) (entlast)) (defun ed (e l) (apply 'command (mapcar '(lambda (x) (if (= x 'e) e x)) l)) (gs e)) (defun turned () (uc '(\"_W\")) (uc '(\"_O\" (10.0 0.0 0.0))) (uc '(\"_Z\" 90))) (defun tilted () (uc '(\"_W\")) (uc '(\"_O\" (1.0 2.0 3.0))) (uc '(\"_X\" 90))) (defun cs (s / i r) (setq i 0) (if s (repeat (sslength s) (setq r (cons (cdr (assoc 62 (entget (ssname s i)))) r) i (1+ i)))) (vl-sort r '<)) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"ELEVATION\" 0.0) "
  "AutoLISP: UC the command UCS, then its variables; NW a command, then what it made; ED a command on
the entity E, then that entity; TURNED and TILTED two UCSs; LN a line; CS the colours in a selection.")

(test the-command-ucs-has-the-options-of-the-products
  ;; probes/sunset/probe-ucs-command.lsp
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +ucs-helpers+ source))))
      ;; the origin and the axes, and back
      (is-in '("((\"\" (10.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"\" (10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) 0) (\"\" (10.0 0.0 0.0) (0.0 1.0 0.0) (0.0 0.0 1.0) 0) (\"\" (10.0 0.0 0.0) (-0.5 0.866 0.0) (0.0 0.0 1.0) 0) (\"\" (10.0 0.0 0.0) (0.0 1.0 0.0) (0.0 0.0 1.0) 0) (\"\" (10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"\" (10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1))"
                 "((\"*NO NAME*\" (10.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"*NO NAME*\" (10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) 0) (\"*NO NAME*\" (10.0 0.0 0.0) (0.0 1.0 0.0) (0.0 0.0 1.0) 0) (\"*NO NAME*\" (10.0 0.0 0.0) (-0.5 0.866 0.0) (0.0 0.0 1.0) 0) (\"*NO NAME*\" (10.0 0.0 0.0) (0.0 1.0 0.0) (0.0 0.0 1.0) 0) (\"*NO NAME*\" (10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"*NO NAME*\" (10.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1))")
             "(mapcar 'uc '((\"_O\" (10.0 0.0 0.0)) (\"_Z\" 90) (\"_X\" 90) (\"_Y\" 30) (\"_P\") (\"_P\") (\"_W\") (\"_P\") (\"_W\") (\"\")))")
      ;; points
      (is-in '("((\"\" (5.0 6.0 7.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) \"\" (\"\" (1.0 1.0 0.0) (0.625 0.781 0.0) (-0.781 0.625 0.0) 0) \"\" (\"\" (1.0 1.0 0.0) (0.196 0.981 0.0) (-0.981 0.196 0.0) 0) \"\" (\"\" (1.0 1.0 0.0) (0.0 0.0 1.0) (0.0 1.0 0.0) 0) \"\" (\"\" (0.0 0.0 0.0) (-0.894 0.447 0.0) (-0.359 -0.717 0.598) 0) \"\" (\"\" (0.0 0.0 0.0) (0.6 0.8 0.0) (-0.8 0.6 0.0) 0) \"\")"
                 "((\"*NO NAME*\" (5.0 6.0 7.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) \"\" (\"*NO NAME*\" (1.0 1.0 0.0) (0.625 0.781 0.0) (-0.781 0.625 0.0) 0) \"\" (\"*NO NAME*\" (1.0 1.0 0.0) (0.196 0.981 0.0) (-0.981 0.196 0.0) 0) \"\" (\"*NO NAME*\" (1.0 1.0 0.0) (0.0 0.0 1.0) (0.0 1.0 0.0) 0) \"\" (\"*NO NAME*\" (0.0 0.0 0.0) (-0.894 0.447 0.0) (-0.359 -0.717 0.598) 0) \"\" (\"*NO NAME*\" (0.0 0.0 0.0) (0.6 0.8 0.0) (-0.8 0.6 0.0) 0) \"\")")
             "(apply 'append (mapcar '(lambda (l) (list (uc l) (car (uc '(\"_W\"))))) '(((5.0 6.0 7.0) \"\") ((1.0 1.0 0.0) (4.0 5.0 0.0) \"\") ((1.0 1.0 0.0) (1.0 5.0 0.0) (-3.0 1.0 0.0)) (\"_3\" (1.0 1.0 0.0) (1.0 1.0 5.0) (1.0 4.0 2.0)) (\"_ZA\" (0.0 0.0 0.0) (1.0 2.0 3.0)) (\"_Z\" (0.0 0.0 0.0) (3.0 4.0 0.0)))))")
      ;; the orthographic ones, without the names, which AutoCAD writes in its language
      (is-in "(((0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) ((0.0 0.0 0.0) (-1.0 0.0 0.0) (0.0 1.0 0.0) 0) ((0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 0.0 1.0) 0) ((0.0 0.0 0.0) (-1.0 0.0 0.0) (0.0 0.0 1.0) 0) ((0.0 0.0 0.0) (0.0 -1.0 0.0) (0.0 0.0 1.0) 0) ((0.0 0.0 0.0) (0.0 1.0 0.0) (0.0 0.0 1.0) 0))"
             "(mapcar '(lambda (f) (cdr (uc (list \"_G\" f)))) '(\"_T\" \"_B\" \"_FR\" \"_BA\" \"_L\" \"_RI\"))")
      ;; of an entity
      (is-in '("((\"\" (1.0 2.0 0.0) (0.424 0.566 0.707) (-0.8 0.6 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"\" (1.0 2.0 0.0) (0.424 0.566 0.707) (-0.8 0.6 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"\" (1.0 3.0 3.0) (0.0 1.0 0.0) (0.0 0.0 1.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"\" (3.0 3.0 0.0) (0.878 0.479 0.0) (-0.479 0.878 0.0) 0))"
                 "((\"*NO NAME*\" (1.0 2.0 0.0) (0.424 0.566 0.707) (-0.8 0.6 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"*NO NAME*\" (4.0 6.0 5.0) (-0.424 -0.566 -0.707) (0.8 -0.6 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"*NO NAME*\" (1.0 3.0 3.0) (0.0 0.0 1.0) (0.0 -1.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"*NO NAME*\" (3.0 3.0 0.0) (0.878 0.479 0.0) (-0.479 0.878 0.0) 0))")
             "(setq e (ln)) (list (uc (list \"_OB\" (list e '(1.3 2.4 0.0)))) (uc '(\"_W\")) (uc (list \"_OB\" (list e '(3.7 5.6 4.5)))) (uc '(\"_W\")) (progn (entmake '((0 . \"CIRCLE\") (10 3.0 3.0 1.0) (40 . 2.0) (210 1.0 0.0 0.0))) (uc (list \"_OB\" (list (entlast) '(1.0 3.0 5.0))))) (uc '(\"_W\")) (progn (entmake '((0 . \"TEXT\") (10 3.0 3.0 0.0) (40 . 2.0) (1 . \"abc\") (50 . 0.5))) (uc (list \"_OB\" (list (entlast) '(3.1 3.1 0.0))))))")
      ;; names
      (is-in '("((\"\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"\" (2.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) nil)"
                 "((\"*NO NAME*\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"*NO NAME*\" (2.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) (\"\" (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 1) (\"alpha\" (1.0 2.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) 0) NIL)")
             "(list (uc '(\"_O\" (1.0 2.0 0.0))) (uc '(\"_S\" \"alpha\")) (uc '(\"_W\")) (uc '(\"_R\" \"ALPHA\")) (uc '(\"_O\" (1.0 0.0 0.0))) (uc '(\"_P\")) (uc '(\"_W\")) (uc '(\"_NA\" \"_R\" \"alpha\")) (progn (uc '(\"_D\" \"alpha\")) (tblsearch \"UCS\" \"alpha\")))")
      ;; the view, in the UCS
      (is-in "(((0.0 0.0 1.0) (0.0 0.0 0.0)) ((0.0 0.0 1.0) (0.0 10.0 0.0)) ((0.0 1.0 0.0) (0.0 0.0 -10.0)) T)"
             "(list (rd (nb '(\"VIEWDIR\" \"TARGET\"))) (progn (turned) (rd (nb '(\"VIEWDIR\" \"TARGET\")))) (progn (uc '(\"_X\" 90)) (rd (nb '(\"VIEWDIR\" \"TARGET\")))) (vl-catch-all-error-p (vl-catch-all-apply 'setvar '(\"UCSORG\" (1.0 1.0 1.0)))))"))))

(test commands-draw-in-the-current-ucs
  ;; probes/sunset/probe-ucs-command-2.lsp
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +ucs-helpers+ source))))
      ;; points: of the UCS, of the world, relative, without a Z
      (is-in '("((((0 \"LINE\") (10 10.0 0.0 0.0) (11 6.0 3.0 5.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 0.0 0.0 0.0) (11 3.0 4.0 5.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 9.0 1.0 0.0) (11 9.0 3.0 0.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 9.0 3.0 0.0) (11 6.0 3.0 0.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 10.0 0.0 2.0) (11 6.0 3.0 2.0) (210 0.0 0.0 1.0)) ((0 \"POINT\") (10 8.0 1.0 3.0) (210 0.0 0.0 1.0) (50 4.712))) (((0 \"LINE\") (10 1.0 2.0 3.0) (11 4.0 -3.0 7.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 0.0 0.0 0.0) (11 3.0 4.0 5.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 2.0 2.0 4.0) (11 4.0 2.0 4.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 4.0 2.0 4.0) (11 4.0 2.0 7.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 1.0 0.0 3.0) (11 4.0 0.0 7.0) (210 0.0 -1.0 0.0)) ((0 \"POINT\") (10 2.0 -1.0 5.0) (210 0.0 -1.0 0.0) (50 0.0))))"
                 "((((0 \"LINE\") (10 10.0 0.0 0.0) (11 6.0 3.0 5.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 0.0 0.0 0.0) (11 3.0 4.0 5.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 9.0 1.0 0.0) (11 9.0 3.0 0.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 9.0 3.0 0.0) (11 6.0 3.0 0.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 10.0 0.0 2.0) (11 6.0 3.0 2.0) (210 0.0 0.0 1.0)) ((0 \"POINT\") (10 8.0 1.0 3.0) (210 0.0 0.0 1.0) (50 -1.571))) (((0 \"LINE\") (10 1.0 2.0 3.0) (11 4.0 -3.0 7.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 0.0 0.0 0.0) (11 3.0 4.0 5.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 2.0 2.0 4.0) (11 4.0 2.0 4.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 4.0 2.0 4.0) (11 4.0 2.0 7.0) (210 0.0 -1.0 0.0)) ((0 \"LINE\") (10 1.0 0.0 3.0) (11 4.0 0.0 7.0) (210 0.0 -1.0 0.0)) ((0 \"POINT\") (10 2.0 -1.0 5.0) (210 0.0 -1.0 0.0) (50 0.0))))")
             "(list (progn (turned) (append (nw '(\"_.LINE\" (0.0 0.0 0.0) (3.0 4.0 5.0) \"\")) (nw '(\"_.LINE\" \"*0,0,0\" \"*3,4,5\" \"\")) (nw '(\"_.LINE\" (1.0 1.0 0.0) \"@2,0\" \"@3<90\" \"\")) (progn (setvar \"ELEVATION\" 2.0) (nw '(\"_.LINE\" (0.0 0.0) (3.0 4.0) \"\"))) (progn (setvar \"ELEVATION\" 0.0) (nw '(\"_.POINT\" (1.0 2.0 3.0)))))) (progn (tilted) (append (nw '(\"_.LINE\" (0.0 0.0 0.0) (3.0 4.0 5.0) \"\")) (nw '(\"_.LINE\" \"*0,0,0\" \"*3,4,5\" \"\")) (nw '(\"_.LINE\" (1.0 1.0 0.0) \"@2,0\" \"@3<90\" \"\")) (progn (setvar \"ELEVATION\" 2.0) (nw '(\"_.LINE\" (0.0 0.0) (3.0 4.0) \"\"))) (progn (setvar \"ELEVATION\" 0.0) (nw '(\"_.POINT\" (1.0 2.0 3.0)))))))")
      ;; curves
      (is-in "((((0 \"CIRCLE\") (10 8.0 1.0 3.0) (210 0.0 0.0 1.0)) ((0 \"CIRCLE\") (10 8.0 1.5 0.0) (210 0.0 0.0 1.0)) ((0 \"ARC\") (10 10.0 0.0 0.0) (210 0.0 0.0 1.0) (50 1.571)) ((0 \"ELLIPSE\") (10 8.0 1.0 0.0) (11 0.0 4.0 0.0) (210 0.0 0.0 1.0)) ((0 \"XLINE\") (10 9.0 1.0 0.0) (11 0.0 1.0 0.0))) (((0 \"CIRCLE\") (10 2.0 5.0 1.0) (210 0.0 -1.0 0.0)) ((0 \"CIRCLE\") (10 2.5 5.0 -2.0) (210 0.0 -1.0 0.0)) ((0 \"ARC\") (10 1.0 3.0 -2.0) (210 0.0 -1.0 0.0) (50 0.0)) ((0 \"ELLIPSE\") (10 2.0 2.0 5.0) (11 4.0 0.0 0.0) (210 0.0 -1.0 0.0)) ((0 \"XLINE\") (10 2.0 2.0 4.0) (11 1.0 0.0 0.0))))"
             "(list (progn (turned) (append (nw '(\"_.CIRCLE\" (1.0 2.0 3.0) 4.0)) (nw '(\"_.CIRCLE\" \"_2P\" (0.0 0.0 0.0) (3.0 4.0 0.0))) (nw '(\"_.ARC\" (1.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0))) (nw '(\"_.ELLIPSE\" \"_C\" (1.0 2.0 0.0) (5.0 2.0 0.0) 2.0)) (nw '(\"_.XLINE\" \"_H\" (1.0 1.0 0.0) \"\")))) (progn (tilted) (append (nw '(\"_.CIRCLE\" (1.0 2.0 3.0) 4.0)) (nw '(\"_.CIRCLE\" \"_2P\" (0.0 0.0 0.0) (3.0 4.0 0.0))) (nw '(\"_.ARC\" (1.0 0.0 0.0) (0.0 1.0 0.0) (-1.0 0.0 0.0))) (nw '(\"_.ELLIPSE\" \"_C\" (1.0 2.0 0.0) (5.0 2.0 0.0) 2.0)) (nw '(\"_.XLINE\" \"_H\" (1.0 1.0 0.0) \"\")))))")
      ;; polylines
      (is-in "((((0 \"LWPOLYLINE\") (38 1.0) (10 10.0 0.0) (10 10.0 4.0) (10 7.0 4.0) (210 0.0 0.0 1.0)) ((0 \"LWPOLYLINE\") (38 0.0) (10 10.0 0.0) (10 10.0 4.0) (10 7.0 4.0) (10 7.0 0.0) (210 0.0 0.0 1.0)) ((0 \"LWPOLYLINE\") (38 0.0) (10 6.25 3.0) (10 7.75 3.0) (210 0.0 0.0 1.0))) (((0 \"LWPOLYLINE\") (38 -1.0) (10 1.0 3.0) (10 5.0 3.0) (10 5.0 6.0) (210 0.0 -1.0 0.0)) ((0 \"LWPOLYLINE\") (38 -2.0) (10 1.0 3.0) (10 5.0 3.0) (10 5.0 6.0) (10 1.0 6.0) (210 0.0 -1.0 0.0)) ((0 \"LWPOLYLINE\") (38 -2.0) (10 3.25 6.0) (10 4.75 6.0) (210 0.0 -1.0 0.0))))"
             "(list (progn (turned) (append (nw '(\"_.PLINE\" (0.0 0.0 1.0) (4.0 0.0 1.0) (4.0 3.0 1.0) \"_C\")) (nw '(\"_.RECTANG\" (0.0 0.0 0.0) (4.0 3.0 0.0))) (nw '(\"_.DONUT\" 1.0 2.0 (3.0 3.0 0.0) \"\")))) (progn (tilted) (append (nw '(\"_.PLINE\" (0.0 0.0 1.0) (4.0 0.0 1.0) (4.0 3.0 1.0) \"_C\")) (nw '(\"_.RECTANG\" (0.0 0.0 0.0) (4.0 3.0 0.0))) (nw '(\"_.DONUT\" 1.0 2.0 (3.0 3.0 0.0) \"\")))))")
      ;; texts and a block
      (is-in "((((0 \"TEXT\") (10 8.0 1.0 3.0) (50 2.094) (11 0.0 0.0 3.0) (210 0.0 0.0 1.0)) ((0 \"INSERT\") (10 8.0 1.0 3.0) (50 2.094) (210 0.0 0.0 1.0))) (((0 \"TEXT\") (10 2.0 5.0 1.0) (50 0.524) (11 0.0 0.0 1.0) (210 0.0 -1.0 0.0)) ((0 \"INSERT\") (10 2.0 5.0 1.0) (50 0.524) (210 0.0 -1.0 0.0))))"
             "(entmake '((0 . \"BLOCK\") (2 . \"UCB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (list (progn (turned) (append (nw '(\"_.TEXT\" (1.0 2.0 3.0) 2.5 30 \"abc\")) (nw '(\"_.-INSERT\" \"UCB\" (1.0 2.0 3.0) 2.0 2.0 30)))) (progn (tilted) (append (nw '(\"_.TEXT\" (1.0 2.0 3.0) 2.5 30 \"abc\")) (nw '(\"_.-INSERT\" \"UCB\" (1.0 2.0 3.0) 2.0 2.0 30)))))"))))

(test commands-edit-in-the-current-ucs
  ;; probes/sunset/probe-ucs-command-2.lsp and -3
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +ucs-helpers+ source))))
      ;; a displacement, an axis, a base
      (is-in "((((0 \"LINE\") (10 -1.0 3.0 3.0) (11 2.0 7.0 8.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 -1.0 3.0 3.0) (11 2.0 7.0 8.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 1.206 -2.768 0.0) (11 1.804 2.196 5.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 -7.0 3.0 0.0) (11 -1.0 11.0 10.0) (210 0.0 0.0 1.0)) (((0 \"LINE\") (10 1.0 -2.0 0.0) (11 4.0 -6.0 5.0) (210 0.0 0.0 1.0))) ((0 \"LINE\") (10 8.0 -9.0 0.0) (11 4.0 -6.0 5.0) (210 0.0 0.0 1.0))) (((0 \"LINE\") (10 2.0 -1.0 2.0) (11 5.0 3.0 7.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 2.0 -1.0 2.0) (11 5.0 3.0 7.0) (210 0.0 0.0 1.0)) ((0 \"LINE\") (10 2.5 2.0 0.402) (11 2.598 6.0 6.232) (210 -0.5 0.0 0.866)) ((0 \"LINE\") (10 0.0 2.0 -4.0) (11 6.0 10.0 6.0) (210 0.0 0.0 1.0)) (((0 \"LINE\") (10 1.0 2.0 0.0) (11 -2.0 6.0 5.0) (210 0.0 0.0 1.0))) ((0 \"LINE\") (10 4.0 2.0 3.0) (11 -1.0 6.0 6.0) (210 -1.0 0.0 0.0))))"
             "(list (progn (turned) (list (ed (ln) '(\"_.MOVE\" e \"\" (0.0 0.0 0.0) (1.0 2.0 3.0))) (ed (ln) '(\"_.MOVE\" e \"\" (1.0 2.0 3.0) \"\")) (ed (ln) '(\"_.ROTATE\" e \"\" (0.0 0.0 0.0) 30)) (ed (ln) '(\"_.SCALE\" e \"\" (1.0 1.0 0.0) 2.0)) (nw (list \"_.MIRROR\" (ln) \"\" '(0.0 0.0 0.0) '(0.0 1.0 0.0) \"_N\")) (ed (ln) '(\"_.ROTATE3D\" e \"\" \"_Z\" (0.0 0.0 0.0) 90)))) (progn (tilted) (list (ed (ln) '(\"_.MOVE\" e \"\" (0.0 0.0 0.0) (1.0 2.0 3.0))) (ed (ln) '(\"_.MOVE\" e \"\" (1.0 2.0 3.0) \"\")) (ed (ln) '(\"_.ROTATE\" e \"\" (0.0 0.0 0.0) 30)) (ed (ln) '(\"_.SCALE\" e \"\" (1.0 1.0 0.0) 2.0)) (nw (list \"_.MIRROR\" (ln) \"\" '(0.0 0.0 0.0) '(0.0 1.0 0.0) \"_N\")) (ed (ln) '(\"_.ROTATE3D\" e \"\" \"_Z\" (0.0 0.0 0.0) 90)))))")
      ;; a block has the axes of the UCS, and new entities
      (is-in '("(nil ((0 \"LINE\") (10 1.0 8.0 0.0) (11 5.0 5.0 5.0) (210 0.0 0.0 1.0)))"
                 "(NIL ((0 \"LINE\") (10 1.0 8.0 0.0) (11 5.0 5.0 5.0) (210 0.0 0.0 1.0)))")
             "(turned) (setq e (ln)) (command \"_.-BLOCK\" \"UCN\" '(1.0 1.0 0.0) e \"\") (list (entget e) (gs (cdr (assoc -2 (tblsearch \"BLOCK\" \"UCN\")))))")
      ;; windows
      (is-in '("(((1 5) (3) (1 3 5) (2 3 4)) ((4) (3) (3 4) (1 3 5)) (nil nil nil (1 5)))"
                 "(((1 5) (3) (1 3 5) (2 3 4)) ((4) (3) (3 4) (1 3 5)) (NIL NIL NIL (1 5)))")
             "(foreach c '((1 5.0 0.0 0.0) (2 0.0 5.0 0.0) (3 5.0 5.0 0.0) (4 10.0 5.0 0.0) (5 5.0 0.0 6.0) (6 15.0 0.0 0.0)) (entmake (list '(0 . \"CIRCLE\") (cons 62 (car c)) (cons 10 (cdr c)) '(40 . 1.0)))) (defun sw () (list (cs (ssget \"_W\" '(3.0 -2.0 0.0) '(7.0 2.0 0.0))) (cs (ssget \"_W\" '(3.0 3.0 0.0) '(7.0 7.0 0.0))) (cs (ssget \"_C\" '(4.5 -2.0 0.0) '(5.5 6.0 0.0))) (cs (ssget \"_C\" '(-1.0 4.5 0.0) '(11.0 5.5 0.0))))) (list (sw) (progn (turned) (sw)) (progn (uc '(\"_W\")) (uc '(\"_X\" 90)) (sw)))"))))

(test ssget-reads-its-points-in-the-current-ucs
  ;; probes/sunset/probe-ucs-command-3.lsp and -4
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +ucs-helpers+ source))))
      ;; a polygon, a fence, a point
      (is-in '("(((1 5) (1 3 5) (2 3 4) (5) nil (3)) (2 3 4) ((4) (3 4) (1 3 5) (4) nil (3)))"
                 "(((1 5) (1 3 5) (2 3 4) (5) NIL (3)) (4 3 2) ((4) (3 4) (1 3 5) (4) NIL (3)))")
             "(foreach c '((1 5.0 0.0 0.0) (2 0.0 5.0 0.0) (3 5.0 5.0 0.0) (4 10.0 5.0 0.0) (5 5.0 0.0 6.0) (6 15.0 0.0 0.0)) (entmake (list '(0 . \"CIRCLE\") (cons 62 (car c)) (cons 10 (cdr c)) '(40 . 1.0)))) (defun sp () (list (cs (ssget \"_WP\" '((3.0 -2.0 0.0) (7.0 -2.0 0.0) (7.0 2.0 0.0) (3.0 2.0 0.0)))) (cs (ssget \"_CP\" '((4.5 -2.0 0.0) (5.5 -2.0 0.0) (5.5 6.0 0.0) (4.5 6.0 0.0)))) (cs (ssget \"_F\" '((-2.0 5.0 0.0) (12.0 5.0 0.0)))) (cs (ssget '(6.0 0.0 0.0))) (cs (ssget '(5.0 -4.0 0.0))) (cs (ssget \"_CP\" '((4.5 -2.0 0.0) (5.5 -2.0 0.0) (5.5 6.0 0.0) (4.5 6.0 0.0)) '((62 . 3)))))) (defun od (s / i r) (setq i 0) (repeat (sslength s) (setq r (cons (cdr (assoc 62 (entget (ssname s i)))) r) i (1+ i))) (reverse r)) (list (sp) (od (ssget \"_F\" '((-2.0 5.0 0.0) (12.0 5.0 0.0)))) (progn (turned) (sp)))")
      ;; the sides of a window are those of the screen
      (is-in '("(nil (2) (1 2) 1)"
                 "(NIL (2) (1 2) 1)")
             "(foreach c '((1 3.0 7.0 0.0) (2 5.0 2.0 0.0)) (entmake (list '(0 . \"CIRCLE\") (cons 62 (car c)) (cons 10 (cdr c)) '(40 . 1.0)))) (uc '(\"_Z\" 45)) (list (cs (ssget \"_W\" '(0.0 0.0 0.0) '(10.0 10.0 0.0))) (cs (ssget \"_W\" '(0.0 0.0 0.0) '(10.0 0.5 0.0))) (cs (ssget \"_C\" '(0.0 0.0 0.0) '(10.0 0.5 0.0))) (progn (command \"_.ERASE\" \"_W\" '(0.0 0.0 0.0) '(10.0 0.5 0.0) \"\") (cdr (assoc 62 (entget (entnext))))))"))))

(test the-direction-of-an-mtext
  ;; probes/sunset/probe-mtext-direction.lsp
  (%with-fit-checks
      ;; the last of the direction and the angle counts, but not for ENTMOD a direction alone
      (is-fit '("(((0.0 (1.0 0.0 0.0) 0.0) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (1.571 (0.0 1.0 0.0) 1.571) (0.25 (0.969 0.247 0.0) 0.25) (0.25 (0.969 0.247 0.0) 0.25) (1.0 (0.54 0.841 0.0) 1.0)) ((-0.785 (1.0 0.0 0.0) -0.785) (0.5 (0.282 0.96 0.0) 0.5) (0.785 (0.0 1.0 0.0) 0.785) (0.5 (0.282 0.96 0.0) 0.5) (0.785 (0.0 1.0 0.0) 0.785) (0.785 (0.0 1.0 0.0) 0.785) (0.25 (0.51 0.86 0.0) 0.25) (0.25 (0.51 0.86 0.0) 0.25) (1.0 (-0.213 0.977 0.0) 1.0)) ((0.0 (1.0 0.0 0.0) 0.0) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (1.571 (0.0 1.0 0.0) 1.571) (0.25 (0.969 0.247 0.0) 0.25) (0.25 (0.969 0.247 0.0) 0.25) (1.0 (0.54 0.841 0.0) 1.0)))"
                 "(((0.0 (1.0 0.0 0.0) 0.0) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (1.571 (0.0 1.0 0.0) 1.571) (0.25 (0.969 0.247 0.0) 0.25) (0.25 (0.969 0.247 0.0) 0.25) (1.0 (0.54 0.841 0.0) 1.0)) ((0.0 (1.0 0.0 0.0) 5.498) (0.5 (0.878 0.479 0.0) 5.998) (1.571 (0.0 1.0 0.0) 0.785) (0.5 (0.878 0.479 0.0) 5.998) (1.571 (0.0 1.0 0.0) 0.785) (1.571 (0.0 1.0 0.0) 0.785) (0.25 (0.969 0.247 0.0) 5.748) (0.25 (0.969 0.247 0.0) 5.748) (1.785 (-0.213 0.977 0.0) 1.0)) ((0.0 (1.0 0.0 0.0) 0.0) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (0.5 (0.878 0.479 0.0) 0.5) (1.571 (0.0 1.0 0.0) 1.571) (1.571 (0.0 1.0 0.0) 1.571) (0.25 (0.969 0.247 0.0) 0.25) (0.25 (0.969 0.247 0.0) 0.25) (1.0 (0.54 0.841 0.0) 1.0)))")
             "(setvar \"CMDECHO\" 0) (defun mk (l) (entmakex (append '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"abc\") (71 . 1)) l))) (defun an (e / d) (setq d (entget e)) (rd (list (cdr (assoc 50 d)) (cdr (assoc 11 d)) (vla-get-rotation (vlax-ename->vla-object e))))) (defun st (e l / d) (setq d (entget e)) (foreach g l (setq d (subst g (assoc (car g) d) d))) (entmod d) (an e)) (defun al (/ e) (list (an (mk nil)) (an (mk '((50 . 0.5)))) (an (mk '((11 0.0 2.0 0.0)))) (an (mk '((11 0.0 1.0 0.0) (50 . 0.5)))) (an (setq e (mk '((50 . 0.5) (11 0.0 1.0 0.0))))) (st e '((11 -1.0 0.0 0.0))) (st e '((50 . 0.25))) (progn (entmod (list (cons -1 e) '(0 . \"MTEXT\") '(11 0.0 -1.0 0.0))) (an e)) (progn (vla-put-rotation (vlax-ename->vla-object e) 1.0) (an e)))) (list (al) (progn (command \"_.UCS\" \"_Z\" 45) (al)) (progn (command \"_.UCS\" \"_W\") (command \"_.UCS\" \"_X\" 90) (al)))")))

(defparameter +entmade-dimension-helpers+
  "(entmake (list (cons 0 \"DIMSTYLE\") (cons 100 \"AcDbSymbolTableRecord\") (cons 100 \"AcDbDimStyleTableRecord\") (cons 2 \"Own\") (cons 70 0))) (defun rd (v) (cond ((= (type v) 'REAL) (/ (fix (+ (* v 1000.0) (if (< v 0) -0.5 0.5))) 1000.0)) ((listp v) (if v (cons (rd (car v)) (rd (cdr v))))) (t v))) (defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 8 12 67 330 340 410 280 41 71 72 73 74 75 53 54 51 100))) (rd (entget e))))) (defun kinds (e / b l) (setq b (cdr (assoc -2 (tblsearch \"BLOCK\" (cdr (assoc 2 (entget e))))))) (while b (setq l (cons (cdr (assoc 0 (entget b))) l) b (entnext b))) (acad_strlsort l)) (defun dm (l) (entmakex (append '((0 . \"DIMENSION\") (100 . \"AcDbEntity\") (100 . \"AcDbDimension\")) (if (assoc 3 l) nil '((3 . \"own\"))) l))) (defun lin (l) (dm (append l '((10 0.0 5.0 0.0) (70 . 32) (100 . \"AcDbAlignedDimension\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (100 . \"AcDbRotatedDimension\"))))) "
  "AutoLISP: SH the groups of a dimension, KINDS those of the entities of its block; DM makes a\ndimension, LIN a horizontal one between (0 0) and (4 0).")


(test entmake-of-a-dimension-lays-it-out
  ;; probes/sunset/probe-entmake-annotation.lsp and -2
  (%with-fit-checks
    (flet ((is-in (expected source)
             (is-fit expected (concatenate 'string +entmade-dimension-helpers+ source))))
      ;; without the points: the origin
      (is-in "(((2 . \"*D1\") (10 1.6 6.2 0.0) (11 -0.4 4.7 0.0) (70 . 33) (1 . \"\") (42 . 5.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 3.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D2\") (10 0.0 0.0 0.0) (11 2.535 6.0 0.0) (70 . 38) (1 . \"\") (42 . 2.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 3.0 2.0 0.0) (14 3.0 6.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D3\") (10 0.0 0.0 0.0) (11 5.0 0.0 0.0) (70 . 164) (1 . \"\") (42 . 4.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 0.0 0.0 0.0) (15 4.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)))"
             "(mapcar '(lambda (l) (sh (dm l))) '(((70 . 33) (10 0.0 5.0 0.0) (100 . \"AcDbAlignedDimension\") (14 4.0 3.0 0.0)) ((70 . 38) (100 . \"AcDbOrdinateDimension\") (13 3.0 2.0 0.0) (14 3.0 6.0 0.0)) ((70 . 36) (40 . 1.0) (100 . \"AcDbRadialDimension\") (15 4.0 0.0 0.0))))")
      ;; the type is needed, the markers on AutoCAD
      (is-in '("(nil nil nil nil nil)"
                 "(NIL T T NIL T)")
             "(mapcar '(lambda (l) (if (entmakex l) t)) '(((0 . \"DIMENSION\") (100 . \"AcDbEntity\") (100 . \"AcDbDimension\") (10 0.0 5.0 0.0) (100 . \"AcDbAlignedDimension\") (14 4.0 0.0 0.0)) ((0 . \"DIMENSION\") (70 . 33) (10 0.0 5.0 0.0) (14 4.0 0.0 0.0)) ((0 . \"DIMENSION\") (70 . 32) (100 . \"AcDbEntity\") (100 . \"AcDbDimension\") (100 . \"AcDbAlignedDimension\") (14 4.0 0.0 0.0)) ((0 . \"MLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbMline\") (10 0.0 0.0 0.0) (72 . 0)) ((0 . \"RAY\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))))")
      ;; it is laid out again, its text at the place of the user
      (is-in "(((2 . \"*D1\") (10 4.0 5.0 0.0) (11 2.0 5.0 0.0) (70 . 32) (1 . \"a<>\") (42 . 4.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D2\") (10 4.0 5.0 0.0) (11 2.0 5.0 0.0) (70 . 32) (1 . \"\") (42 . 4.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D3\") (10 4.0 9.0 0.0) (11 9.0 9.0 0.0) (70 . 160) (1 . \"\") (42 . 4.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D4\") (10 4.0 5.0 0.0) (11 -2.0 5.0 0.0) (70 . 32) (1 . \"\") (42 . 4.0) (52 . 0.0) (210 0.0 0.0 -1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)))"
             "(mapcar '(lambda (l) (sh (lin l))) '(((1 . \"a<>\")) ((42 . 99.0)) ((70 . 160) (11 9.0 9.0 0.0)) ((210 0.0 0.0 -1.0))))")
      ;; its block
      (is-in '("((\"LINE\" \"LINE\" \"LINE\" \"LINE\" \"MTEXT\" \"POINT\" \"POINT\" \"POINT\" \"SOLID\" \"SOLID\") T nil nil)"
                 "((\"LINE\" \"LINE\" \"LINE\" \"LINE\" \"MTEXT\" \"POINT\" \"POINT\" \"POINT\" \"SOLID\" \"SOLID\") T T T)")
             "(setq a (lin nil)) (setq b (entmakex (entget a))) (list (kinds a) (equal (assoc 2 (entget a)) (assoc 2 (entget b))) (if (lin '((2 . \"*D99\"))) t) (if (lin '((3 . \"NOPE\"))) t))")
      ;; two lines that cross
      (is-in "(((2 . \"*D1\") (10 1.0 4.0 0.0) (11 3.305 2.622 0.0) (70 . 34) (1 . \"\") (42 . 1.249) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (15 0.0 1.0 0.0) (16 3.768 1.814 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D2\") (10 1.0 4.0 0.0) (11 -1.999 2.31 0.0) (70 . 34) (1 . \"\") (42 . 1.893) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 4.0 0.0 0.0) (15 0.0 1.0 0.0) (16 -1.2 2.713 0.0) (40 . 0.0) (50 . 0.0)))"
             "(mapcar '(lambda (p) (sh (dm (list '(70 . 34) '(10 1.0 4.0 0.0) '(100 . \"AcDb2LineAngularDimension\") '(13 0.0 0.0 0.0) '(14 4.0 0.0 0.0) '(15 0.0 1.0 0.0) (cons 16 p))))) '((3.0 3.0 0.0) (-3.0 1.0 0.0)))")
      ;; ENTMOD
      (is-in "(((2 . \"*D1\") (10 6.0 5.0 0.0) (11 3.0 5.0 0.0) (70 . 32) (1 . \"\") (42 . 6.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 6.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D1\") (10 6.0 8.0 0.0) (11 3.0 8.0 0.0) (70 . 32) (1 . \"\") (42 . 6.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 6.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D1\") (10 6.0 8.0 0.0) (11 3.0 8.0 0.0) (70 . 32) (1 . \"\") (42 . 6.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 6.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)) ((2 . \"*D1\") (10 6.0 9.0 0.0) (11 9.0 9.0 0.0) (70 . 160) (1 . \"\") (42 . 6.0) (52 . 0.0) (210 0.0 0.0 1.0) (3 . \"Own\") (13 0.0 0.0 0.0) (14 6.0 0.0 0.0) (15 0.0 0.0 0.0) (16 0.0 0.0 0.0) (40 . 0.0) (50 . 0.0)))"
             "(setq a (lin nil)) (mapcar '(lambda (l / d) (setq d (entget a)) (foreach g l (setq d (subst g (assoc (car g) d) d))) (entmod d) (sh a)) '(((14 6.0 0.0 0.0)) ((10 0.0 8.0 0.0)) ((11 9.0 9.0 0.0)) ((70 . 160) (11 9.0 9.0 0.0))))"))))

(test entmake-of-leaders-tolerances-and-multilines
  ;; probes/sunset/probe-entmake-annotation.lsp and -2
  (%with-fit-checks
      ;; a leader
      (is-fit '("(((71 . 1) (72 . 0) (73 . 3) (74 . 1) (75 . 0) (40 . 0.0) (41 . 0.0) (76 . 2) (10 0.0 0.0 0.0) (10 4.0 3.0 0.0) (211 1.0 0.0 0.0) (210 0.0 0.0 1.0) (212 0.0 0.0 0.0) (213 0.0 0.0 0.0)) ((71 . 0) (72 . 1) (73 . 0) (74 . 0) (75 . 0) (40 . 0.0) (41 . 0.0) (76 . 2) (10 0.0 0.0 0.0) (10 6.0 3.0 0.0) (211 0.0 1.0 0.0) (210 0.0 0.0 1.0) (212 0.0 0.0 0.0) (213 0.0 0.0 0.0)))"
                 "(((71 . 1) (72 . 0) (73 . 3) (74 . 1) (75 . 0) (40 . 0.0) (41 . 0.0) (76 . 2) (10 0.0 0.0 0.0) (10 4.0 3.0 0.0) (211 1.0 0.0 0.0) (210 0.0 0.0 1.0) (212 0.0 0.0 0.0) (213 0.0 0.0 0.0)) ((71 . 0) (72 . 1) (73 . 0) (74 . 0) (75 . 0) (40 . 0.0) (41 . 0.0) (76 . 2) (10 0.0 0.0 0.0) (10 6.0 3.0 0.0) (211 0.0 2.0 0.0) (210 0.0 0.0 1.0) (212 0.0 0.0 0.0) (213 0.0 0.0 0.0)))")
             "(defun all (e) (vl-remove-if '(lambda (g) (or (equal g (cons 3 (getvar \"DIMSTYLE\"))) (member (car g) '(-1 0 5 8 67 330 340 410 100)))) (entget e))) (defun mk (y m l) (all (entmakex (append (list (cons 0 y) '(100 . \"AcDbEntity\") (cons 100 m)) l)))) (setq h \"AcDbLeader\") (list (mk \"LEADER\" h '((10 0.0 0.0 0.0) (10 4.0 3.0 0.0))) (mk \"LEADER\" h '((71 . 0) (72 . 1) (73 . 0) (74 . 0) (75 . 1) (76 . 9) (10 0.0 0.0 0.0) (10 4.0 3.0 0.0) (10 6.0 3.0 0.0) (211 0.0 2.0 0.0))))")
      ;; a tolerance, a ray
      (is-fit '("(((10 0.0 0.0 0.0) (1 . \"a\") (210 0.0 0.0 1.0) (11 0.0 1.0 0.0)) ((10 0.0 0.0 0.0) (1 . \"\") (210 0.0 0.0 1.0) (11 1.0 0.0 0.0)) ((10 0.0 0.0 0.0) (11 0.0 0.0 1.0)) ((10 0.0 0.0 0.0) (11 0.0 1.0 0.0)))"
                 "(((10 0.0 0.0 0.0) (1 . \"a\") (210 0.0 0.0 1.0) (11 0.0 2.0 0.0)) ((3 . \"\") (10 0.0 0.0 0.0) (1 . \"\") (210 0.0 0.0 1.0) (11 1.0 0.0 0.0)) ((10 0.0 0.0 0.0) (11 0.0 0.0 1.0)) ((10 0.0 0.0 0.0) (11 0.0 2.0 0.0)))")
             "(defun all (e) (vl-remove-if '(lambda (g) (or (equal g (cons 3 (getvar \"DIMSTYLE\"))) (member (car g) '(-1 0 5 8 67 330 340 410 100)))) (entget e))) (defun mk (y m l) (all (entmakex (append (list (cons 0 y) '(100 . \"AcDbEntity\") (cons 100 m)) l)))) (list (mk \"TOLERANCE\" \"AcDbFcf\" '((1 . \"a\") (11 0.0 2.0 0.0))) (mk \"TOLERANCE\" \"AcDbFcf\" '((3 . \"NOPE\"))) (mk \"RAY\" \"AcDbRay\" nil) (mk \"XLINE\" \"AcDbXline\" '((11 0.0 2.0 0.0))))")
      ;; a multiline
      (is-fit '("(((2 . \"STANDARD\") (40 . 1.0) (70 . 0) (71 . 1) (72 . 1) (73 . 2) (10 0.0 0.0 0.0) (210 0.0 0.0 0.0) (11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2) (41 . 0.0) (41 . 0.0) (75 . 0) (74 . 2) (41 . -1.0) (41 . 0.0) (75 . 0)) ((2 . \"STANDARD\") (40 . 1.0) (70 . 0) (71 . 1) (72 . 1) (73 . 0) (10 0.0 0.0 0.0) (210 0.0 0.0 0.0) (11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0)))"
                 "(((2 . \"Standard\") (40 . 20.0) (70 . 0) (71 . 1) (72 . 1) (73 . 2) (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2) (41 . 0.0) (41 . 0.0) (75 . 0) (74 . 2) (41 . -1.0) (41 . 0.0) (75 . 0)) ((2 . \"Standard\") (40 . 20.0) (70 . 0) (71 . 1) (72 . 1) (73 . 0) (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2) (41 . 0.0) (41 . 0.0) (75 . 0) (74 . 2) (41 . -1.0) (41 . 0.0) (75 . 0)))")
             "(defun all (e) (vl-remove-if '(lambda (g) (or (equal g (cons 3 (getvar \"DIMSTYLE\"))) (member (car g) '(-1 0 5 8 67 330 340 410 100)))) (entget e))) (defun mk (y m l) (all (entmakex (append (list (cons 0 y) '(100 . \"AcDbEntity\") (cons 100 m)) l)))) (setvar \"CMLSCALE\" 20.0) (setq v '((11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2) (41 . 0.0) (41 . 0.0) (75 . 0) (74 . 2) (41 . -1.0) (41 . 0.0) (75 . 0))) (list (mk \"MLINE\" \"AcDbMline\" (append '((2 . \"Standard\") (71 . 1) (72 . 1) (73 . 2) (10 0.0 0.0 0.0)) v)) (mk \"MLINE\" \"AcDbMline\" (append '((2 . \"Standard\") (71 . 1) (72 . 1) (10 0.0 0.0 0.0)) v)))")
      ;; the current layer
      (is-fit "(\"CUR\" \"CUR\")"
             "(command \"_.-LAYER\" \"_M\" \"CUR\" \"\") (mapcar '(lambda (l) (cdr (assoc 8 (entget (entmakex l))))) '(((0 . \"LINE\") (10 0.0 0.0 0.0) (11 4.0 0.0 0.0)) ((0 . \"LEADER\") (100 . \"AcDbEntity\") (100 . \"AcDbLeader\") (10 0.0 0.0 0.0) (10 4.0 3.0 0.0))))")))

(test entmake-of-hatches
  ;; probes/sunset/probe-entmake-hatch.lsp, -2 and -3
  (%with-fit-checks
      ;; the kinds of boundaries; the bulges
      (is-fit '("((nil T T nil T) ((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1) (92 . 3) (72 . 0) (73 . 1) (93 . 2) (10 2.0 0.0 0.0) (10 -2.0 0.0 0.0) (97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0) (450 . 0) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 0.0) (453 . 0) (470 . \"\")) ((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1) (92 . 2) (72 . 1) (73 . 1) (93 . 2) (10 2.0 0.0 0.0) (42 . 1.0) (10 -2.0 0.0 0.0) (42 . 1.0) (97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0) (450 . 0) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 0.0) (453 . 0) (470 . \"\")))"
                 "((NIL T T T T) ((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1) (92 . 3) (72 . 0) (73 . 1) (93 . 2) (10 2.0 0.0 0.0) (10 -2.0 0.0 0.0) (97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) ((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1) (92 . 2) (72 . 1) (73 . 1) (93 . 2) (10 2.0 0.0 0.0) (42 . 1.0) (10 -2.0 0.0 0.0) (42 . 1.0) (97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)))")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (list (mapcar '(lambda (k) (if (entmakex (hh \"SOLID\" 1 (pl k 0.0) tl)) t)) '(1 2 3 6 18)) (sh (entmakex (hh \"SOLID\" 1 (pl 3 0.0) tl))) (sh (entmakex (hh \"SOLID\" 1 (pl 2 1.0) tl))))")
      ;; each group in its place, on AutoCAD
      (is-fit '("(T nil nil nil nil nil)"
                 "(T NIL T T T NIL)")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (mapcar '(lambda (l) (if (entmakex l) t)) (list (hh \"SOLID\" 1 ci tl) (hh \"SOLID\" 1 ci (cdr tl)) (hh \"SOLID\" 1 ci '((97 . 0) (76 . 1) (75 . 1) (98 . 0))) (hh \"SOLID\" 0 ci tl) (hh \"SOLID\" 1 (subst '(91 . 2) '(91 . 1) ci) tl) (hh \"SOLID\" 1 ci '((97 . 0) (75 . 1) (76 . 1) (98 . 1)))))")
      ;; what BricsCAD fills in
      (is-fit '("nil"
                 "((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 1) (91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1) (97 . 0) (75 . 0) (76 . 0) (98 . 0))")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (sh (entmakex (append '((0 . \"HATCH\") (70 . 1)) (cdr ci) '((97 . 0)))))")
      ;; the lines of a known pattern, of another, of the user
      (is-fit '("(((2 . \"ANSI31\") (70 . 0) (76 . 1) (52 . 0.0) (41 . 2.0) (77 . 0) (78 . 1) (53 . 0.785398) (45 . -4.49013) (46 . 4.49013) (79 . 0)) ((2 . \"QQQ\") (70 . 0) (76 . 2) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.0) (45 . 0.0) (46 . 0.5) (79 . 2) (49 . 0.25) (49 . -0.125)) ((2 . \"_U\") (70 . 0) (76 . 0) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.0) (45 . 0.0) (46 . 1.0) (79 . 0)))"
                 "(((2 . \"ansi31\") (70 . 0) (76 . 1) (52 . 0.0) (41 . 2.0) (77 . 0) (78 . 1) (53 . 0.785398163397448) (45 . -4.49012799309962) (46 . 4.49012799309962) (79 . 0)) ((2 . \"QQQ\") (70 . 0) (76 . 2) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.0) (45 . 0.0) (46 . 0.5) (79 . 2) (49 . 0.25) (49 . -0.125)) ((2 . \"_U\") (70 . 0) (76 . 0) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0)))")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (mapcar '(lambda (x) (lines (entmakex (hh (car x) 0 ci (cdr x))))) (list (cons \"ansi31\" (subst '(41 . 2.0) '(41 . 1.0) tn)) (cons \"QQQ\" '((97 . 0) (75 . 1) (76 . 2) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.0) (43 . 0.0) (44 . 0.0) (45 . 0.0) (46 . 0.5) (79 . 2) (49 . 0.25) (49 . -0.125) (98 . 0))) (cons \"_U\" (subst '(76 . 0) '(76 . 1) tn))))")
      ;; edges of all kinds
      (is-fit '("((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1) (92 . 1) (93 . 3) (72 . 4) (94 . 1) (73 . 0) (74 . 0) (95 . 4) (96 . 2) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 4.0 0.0 0.0) (97 . 0) (72 . 3) (10 2.0 0.0 0.0) (11 2.0 0.0 0.0) (40 . 0.5) (50 . 0.0) (51 . 3.0) (73 . 1) (72 . 1) (10 0.0 0.0 0.0) (11 0.0 0.0 0.0) (97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0) (450 . 0) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 0.0) (453 . 0) (470 . \"\"))"
                 "((8 . \"0\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1) (92 . 1) (93 . 3) (72 . 4) (94 . 1) (73 . 0) (74 . 0) (95 . 4) (96 . 2) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 4.0 0.0 0.0) (97 . 0) (72 . 3) (10 2.0 0.0 0.0) (11 2.0 0.0 0.0) (40 . 0.5) (50 . 0.0) (51 . 3.0) (73 . 1) (72 . 1) (10 0.0 0.0 0.0) (11 0.0 0.0 0.0) (97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0))")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (sh (entmakex (hh \"SOLID\" 1 '((91 . 1) (92 . 1) (93 . 3) (72 . 4) (94 . 1) (73 . 0) (74 . 0) (95 . 4) (96 . 2) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 4.0 0.0 0.0) (97 . 0) (72 . 3) (10 2.0 0.0 0.0) (11 2.0 0.0 0.0) (40 . 0.5) (50 . 0.0) (51 . 3.0) (73 . 1) (72 . 1) (10 0.0 0.0 0.0) (11 0.0 0.0 0.0)) tl)))")
      ;; a gradient
      (is-fit '("(((2 . \"SOLID,_O\") (450 . 1) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 1.0) (453 . 1) (463 . 0.0) (421 . 255) (470 . \"LINEAR\")) ((2 . \"SOLID\") (450 . 0) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 0.0) (453 . 0) (470 . \"\")))"
                 "(((2 . \"SOLID\") (450 . 1) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 1.0) (453 . 1) (463 . 0.0) (421 . 255) (470 . \"LINEAR\")) ((2 . \"SOLID\")))")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (mapcar '(lambda (g) (vl-remove-if-not '(lambda (x) (or (= (car x) 2) (> (car x) 400))) (sh (entmakex (hh \"SOLID\" 1 ci (append tl g)))))) '(((450 . 1) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 1.0) (453 . 1) (463 . 0.0) (63 . 5) (421 . 255) (470 . \"LINEAR\")) ((450 . 0) (451 . 0) (460 . 0.0) (461 . 0.0) (452 . 0) (462 . 0.0) (453 . 0) (470 . \"\"))))")
      ;; ENTMOD
      (is-fit '("((nil ((2 . \"SOLID\") (70 . 1) (76 . 1)) nil) (T ((2 . \"ANSI31\") (70 . 0) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.785398) (45 . -2.24506) (46 . 2.24506) (79 . 0)) nil) (T ((2 . \"ANSI31\") (70 . 0) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.785398) (45 . -2.24506) (46 . 2.24506) (79 . 0)) nil))"
                 "((NIL ((2 . \"SOLID\") (70 . 1) (76 . 1)) NIL) (T ((2 . \"ANSI31\") (70 . 0) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.785398163397448) (45 . -2.24506399654981) (46 . 2.24506399654981) (79 . 0)) NIL) (T ((2 . \"ANSI31\") (70 . 0) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 1) (53 . 0.785398163397448) (45 . -2.24506399654981) (46 . 2.24506399654981) (79 . 0)) (62 . 3)))")
             "(defun sh (e / r) (setq r nil) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410 100))) (entget e)))) (defun hh (name flag path tail) (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 name) (cons 70 flag) '(71 . 0)) path tail)) (setq tl '((97 . 0) (75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0 0.0)) tn '((97 . 0) (75 . 1) (76 . 1) (52 . 0.0) (41 . 1.0) (77 . 0) (78 . 0) (98 . 0)) ci '((91 . 1) (92 . 1) (93 . 1) (72 . 2) (10 0.0 0.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.25) (73 . 1))) (defun pl (kind b) (append (list '(91 . 1) (cons 92 kind) '(72 . 1) '(73 . 1) '(93 . 2) '(10 2.0 0.0 0.0) (cons 42 b) '(10 -2.0 0.0) (cons 42 b)))) (defun lines (e) (vl-remove-if-not '(lambda (g) (member (car g) '(2 70 76 52 41 77 78 53 45 46 79 49))) (sh e))) (setvar \"MEASUREMENT\" 1) (setq e (entmakex (hh \"SOLID\" 1 ci tl))) (defun md (l) (list (if (entmod l) t) (lines e) (assoc 62 (sh e)))) (list (md (vl-remove '(97 . 0) (vl-remove-if '(lambda (g) (= (car g) 330)) (entget e)))) (md (subst '(2 . \"ANSI31\") (assoc 2 (entget e)) (vl-remove-if '(lambda (g) (= (car g) 330)) (entget e)))) (md (list (cons -1 e) '(0 . \"HATCH\") '(62 . 3))))")))

(test entmake-of-the-objects-of-dictionaries
  ;; probes/sunset/probe-entmake-objects.lsp and -2
  (%with-fit-checks
      ;; filled in
      (is-fit '("(((100 . \"AcDbDictionary\") (280 . 0) (281 . 1)) ((100 . \"AcDbGroup\") (300 . \"\") (70 . 0) (71 . 1)) ((100 . \"AcDbGroup\") (300 . \"z\") (70 . 1) (71 . 0)) ((100 . \"AcDbWipeoutVariables\") (70 . 1)) ((100 . \"AcDbRasterVariables\") (90 . 0) (70 . 1) (71 . 1) (72 . 1)) ((100 . \"AcDbRasterImageDef\") (90 . 0) (1 . \"\") (10 1.0 1.0 0.0) (11 1.0 1.0 0.0) (280 . 0) (281 . 0)))"
                 "(((100 . \"AcDbDictionary\") (281 . 1)) ((100 . \"AcDbGroup\") (300 . \"\") (70 . 0) (71 . 1)) ((100 . \"AcDbGroup\") (300 . \"z\") (70 . 1) (71 . 0)) ((100 . \"AcDbWipeoutVariables\") (70 . 0)) ((100 . \"AcDbRasterVariables\") (90 . 0) (70 . 1) (71 . 1) (72 . 5)) ((100 . \"AcDbRasterImageDef\") (90 . 0) (1 . \"\") (10 1.0 1.0 0.0) (11 0.0 0.0 0.0) (280 . 1) (281 . 0)))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (mk '(((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\")) ((0 . \"GROUP\") (100 . \"AcDbGroup\")) ((0 . \"GROUP\") (100 . \"AcDbGroup\") (71 . 0) (70 . 1) (300 . \"z\")) ((0 . \"WIPEOUTVARIABLES\") (100 . \"AcDbWipeoutVariables\") (70 . 0)) ((0 . \"RASTERVARIABLES\") (100 . \"AcDbRasterVariables\") (72 . 5)) ((0 . \"IMAGEDEF\") (100 . \"AcDbRasterImageDef\"))))")
      ;; the markers; the groups of a scale
      (is-fit '("(nil nil nil ((100 . \"AcDbScale\") (70 . 0) (300 . \"1:9\") (140 . 1.0) (141 . 9.0) (290 . 0)) nil nil)"
                 "(((100 . \"AcDbGroup\") (300 . \"z\") (70 . 0) (71 . 1)) ((100 . \"AcDbIdBuffer\")) ((100 . \"AcDbMlineStyle\") (2 . \"QQM\") (70 . 0) (3 . \"\") (62 . 256) (51 . 1.5) (52 . 1.5) (71 . 0)) ((100 . \"AcDbScale\") (70 . 0) (300 . \"1:9\") (140 . 1.0) (141 . 9.0) (290 . 0)) ((100 . \"AcDbScale\") (70 . 0) (300 . \"1:9\") (140 . 1.0) (141 . 1.0) (290 . 0)) NIL)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (mk '(((0 . \"GROUP\") (300 . \"z\")) ((0 . \"IDBUFFER\")) ((0 . \"MLINESTYLE\") (2 . \"QQM\") (70 . 0) (3 . \"\") (62 . 256) (51 . 1.5) (52 . 1.5) (71 . 0)) ((0 . \"SCALE\") (100 . \"AcDbScale\") (300 . \"1:9\") (70 . 0) (140 . 1.0) (141 . 9.0) (290 . 0)) ((0 . \"SCALE\") (100 . \"AcDbScale\") (300 . \"1:9\") (70 . 0) (140 . 1.0) (290 . 0)) ((0 . \"ACDBPLACEHOLDER\"))))")
      ;; a variable of a dictionary, and ENTMOD of it
      (is-fit '("(((100 . \"DictionaryVariables\") (280 . 0) (1 . \"a\")) ((100 . \"DictionaryVariables\") (280 . 0) (1 . \"bb\")))"
                 "(((100 . \"DictionaryVariables\") (280 . 0) (1 . \"\")) ((100 . \"DictionaryVariables\") (280 . 0) (1 . \"bb\")))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (setq e (entmakex '((0 . \"DICTIONARYVAR\") (100 . \"DictionaryVariables\") (280 . 0) (1 . \"a\")))) (setq a (sh e)) (entmod (list (cons -1 e) '(0 . \"DICTIONARYVAR\") '(100 . \"DictionaryVariables\") '(280 . 0) '(1 . \"bb\"))) (list a (sh e))")
      ;; the entries of a dictionary; the layers of a filter
      (is-fit '("((-1 0 5 100 280 281 3 360) \"in\" (((100 . \"AcDbFilter\") (100 . \"AcDbLayerFilter\") (8 . \"QQNO\")) ((100 . \"AcDbFilter\") (100 . \"AcDbLayerFilter\"))) nil)"
                 "((-1 0 5 100 280 281 3 360) \"in\" (((100 . \"AcDbFilter\") (100 . \"AcDbLayerFilter\") (8 . \"QQNO\")) ((100 . \"AcDbFilter\") (100 . \"AcDbLayerFilter\") (8 . \"QQNO\"))) NIL)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (setq x (entmakex '((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (1 . \"in\")))) (setq e (entmakex (list '(0 . \"DICTIONARY\") '(100 . \"AcDbDictionary\") '(280 . 1) '(3 . \"ONE\") (cons 350 x)))) (list (mapcar 'car (entget e)) (cdr (assoc 1 (dictsearch e \"ONE\"))) (mk '(((0 . \"LAYER_FILTER\") (100 . \"AcDbFilter\") (100 . \"AcDbLayerFilter\") (8 . \"QQNO\")) ((0 . \"LAYER_FILTER\") (100 . \"AcDbLayerFilter\") (8 . \"QQNO\")))) (tblsearch \"LAYER\" \"QQNO\"))")
      ;; the material of a file is not a layer
      (is-fit "T"
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (if (entmakex '((0 . \"MATERIAL\") (100 . \"AcDbMaterial\") (1 . \"QM\") (8 . \"\"))) t)")))

(test entmake-of-images-shapes-and-viewports
  ;; probes/sunset/probe-entmake-raster.lsp
  (%with-fit-checks
      ;; a wipeout
      (is-fit '("(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 1.0 1.0 0.0) (340 . <Entity name: 0>) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 2) (91 . 4) (14 -0.5 -0.5 0.0) (14 0.5 -0.5 0.0) (14 0.5 0.5 0.0) (14 -0.5 -0.5 0.0)) nil nil)"
                 "(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 1.0 1.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 2) (91 . 4) (14 -0.5 -0.5 0.0) (14 0.5 -0.5 0.0) (14 0.5 0.5 0.0) (14 -0.5 -0.5 0.0) (290 . 0)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 1.0 1.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 2) (91 . 3) (14 -0.5 -0.5 0.0) (14 0.5 -0.5 0.0) (14 0.5 0.5 0.0) (290 . 0)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 1.0 1.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (91 . 2) (14 -0.5 -0.5 0.0) (14 0.5 0.5 0.0) (290 . 0)))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (mk '(((0 . \"WIPEOUT\") (100 . \"AcDbEntity\") (100 . \"AcDbWipeout\") (71 . 2) (14 -0.5 -0.5) (14 0.5 -0.5) (14 0.5 0.5) (14 -0.5 -0.5)) ((0 . \"WIPEOUT\") (100 . \"AcDbEntity\") (100 . \"AcDbWipeout\") (71 . 2) (14 -0.5 -0.5) (14 0.5 -0.5) (14 0.5 0.5)) ((0 . \"WIPEOUT\") (71 . 1) (14 -0.5 -0.5) (14 0.5 0.5))))")
      ;; an image
      (is-fit '("((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbRasterImage\") (90 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 100.0 50.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (91 . 2) (14 -0.5 -0.5 0.0) (14 99.5 49.5 0.0))"
                 "((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbRasterImage\") (90 . 0) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 100.0 50.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (91 . 2) (14 -0.5 -0.5 0.0) (14 99.5 49.5 0.0) (290 . 0))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (setq d (entmakex '((0 . \"IMAGEDEF\") (100 . \"AcDbRasterImageDef\") (1 . \"none.png\") (10 100.0 50.0 0.0)))) (vl-remove-if '(lambda (g) (= (car g) 340)) (sh (entmakex (list '(0 . \"IMAGE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbRasterImage\") (cons 340 d) '(71 . 1) '(14 -0.5 -0.5) '(14 99.5 49.5)))))")
      ;; a shape
      (is-fit '("((nil) (((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbShape\") (10 1.0 2.0 0.0) (40 . 1.0) (2 . \"BOX\") (50 . 0.0) (41 . 1.0) (51 . 0.0) (210 0.0 0.0 1.0)) nil nil))"
                 "((((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbShape\") (10 1.0 2.0 0.0) (40 . 1.0) (2 . \"BOX\") (50 . 0.0) (41 . 1.0) (51 . 0.0) (210 0.0 0.0 1.0))) (((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbShape\") (10 1.0 2.0 0.0) (40 . 1.0) (2 . \"BOX\") (50 . 0.0) (41 . 1.0) (51 . 0.0) (210 0.0 0.0 1.0)) NIL NIL))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (setq s '((0 . \"SHAPE\") (10 1.0 2.0 0.0) (40 . 1.0) (2 . \"BOX\"))) (setq a (mk (list s))) (entmakex '((0 . \"STYLE\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbTextStyleTableRecord\") (2 . \"\") (70 . 1) (40 . 0.0) (41 . 1.0) (50 . 0.0) (71 . 0) (42 . 1.0) (3 . \"ltypeshp.shx\") (4 . \"\"))) (list a (mk (list s (cdr s) '((0 . \"SHAPE\") (40 . 1.0) (2 . \"BOX\")))))")
      ;; viewports, lights
      (is-fit '("((nil nil) (nil nil nil))"
                 "(((69 . 1) (69 . 2)) (((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbViewport\") (10 0.0 0.0 0.0) (40 . 0.0) (41 . 0.0) (68 . 0) (69 . -1) (12 0.0 0.0 0.0) (13 0.0 0.0 0.0) (14 10.0 10.0 0.0) (15 10.0 10.0 0.0) (16 0.0 0.0 1.0) (17 0.0 0.0 0.0) (42 . 50.0) (43 . 0.0) (44 . 0.0) (45 . -1.0) (50 . 0.0) (51 . 0.0) (72 . 100) (90 . 557152) (1 . \"\") (281 . 0) (71 . 1) (74 . 0) (110 0.0 0.0 0.0) (111 1.0 0.0 0.0) (112 0.0 1.0 0.0) (79 . 0) (146 . 0.0) (170 . 0) (61 . 5) (292 . 0) (282 . 1) (141 . 0.0) (142 . 0.0) (63 . 256)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbLight\") (90 . 1) (1 . \"\") (70 . 3) (290 . 1) (63 . 7) (421 . 16777215) (291 . 0) (40 . 1.0) (10 0.0 0.0 0.0) (11 1.0 1.0 1.0) (72 . 0) (292 . 0) (41 . 1.0) (42 . 10.0) (50 . 0.785398163397448) (51 . 0.872664625997165) (293 . 1) (73 . 0) (91 . 256) (280 . 1)) NIL))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (setq v '((0 . \"VIEWPORT\") (100 . \"AcDbEntity\") (67 . 1) (410 . \"Layout1\") (100 . \"AcDbViewport\") (10 5.0 4.0 0.0) (40 . 6.0) (41 . 4.0))) (list (mapcar '(lambda (x) (assoc 69 (sh (entmakex v)))) '(1 2)) (mk '(((0 . \"VIEWPORT\") (100 . \"AcDbEntity\") (100 . \"AcDbViewport\")) ((0 . \"LIGHT\")) ((0 . \"GEOPOSITIONMARKER\")))))")
      ;; the command WIPEOUT
      (is-fit '("(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 1.0 1.0 0.0) (11 6.0 0.0 0.0) (12 0.0 6.0 0.0) (13 1.0 1.0 0.0) (340 . <Entity name: 0>) (70 . 7) (280 . 1) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 2) (91 . 5) (14 -0.5 0.5 0.0) (14 0.5 0.5 0.0) (14 0.5 0.0 0.0) (14 -0.5 -0.166667 0.0) (14 -0.5 0.5 0.0)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 20.0 0.0 0.0) (11 4.0 0.0 0.0) (12 0.0 4.0 0.0) (13 1.0 1.0 0.0) (340 . <Entity name: 0>) (70 . 7) (280 . 1) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 2) (91 . 4) (14 -0.5 0.5 0.0) (14 0.5 0.5 0.0) (14 0.0 -0.25 0.0) (14 -0.5 0.5 0.0)) nil)"
                 "(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 1.0 1.0 0.0) (11 6.0 0.0 0.0) (12 0.0 6.0 0.0) (13 1.0 1.0 0.0) (70 . 7) (280 . 1) (281 . 50) (282 . 50) (283 . 0) (71 . 2) (91 . 5) (14 -0.5 0.5 0.0) (14 0.5 0.5 0.0) (14 0.5 0.0 0.0) (14 -0.5 -0.166666666666667 0.0) (14 -0.5 0.5 0.0) (290 . 0)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbWipeout\") (90 . 0) (10 20.0 0.0 0.0) (11 4.0 0.0 0.0) (12 0.0 4.0 0.0) (13 1.0 1.0 0.0) (70 . 7) (280 . 1) (281 . 50) (282 . 50) (283 . 0) (71 . 2) (91 . 4) (14 -0.5 0.5 0.0) (14 0.5 0.5 0.0) (14 0.0 -0.25 0.0) (14 -0.5 0.5 0.0) (290 . 0)) NIL)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 360 410))) (entget e)))) (defun mk (l) (mapcar '(lambda (d) (sh (entmakex d))) l)) (command \"_.WIPEOUT\" '(1.0 1.0) '(7.0 1.0) '(7.0 4.0) '(1.0 5.0) \"\") (setq a (sh (entlast))) (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 20.0 0.0) (10 24.0 0.0) (10 22.0 3.0))) (setq p (entlast)) (command \"_.WIPEOUT\" \"_P\" p \"_Y\") (list a (sh (entlast)) (entget p))")))

(test entmake-of-the-vertices-of-polylines
  ;; probes/sunset/probe-entmake-solids.lsp
  (%with-fit-checks
      ;; the vertices have the flags of the kind; without one of them nothing is made on AutoCAD
      (is-fit '("(((1 1 1 1) (\"POLYLINE\" \"VERTEX\" \"VERTEX\" \"SEQEND\")) ((1 0 0 0) nil) ((1 0) nil) ((1 1 0 0) nil) ((1 0 0) nil) ((1 1 0 0) nil))"
                 "(((1 1 1 1) (\"POLYLINE\" \"VERTEX\" \"VERTEX\" \"SEQEND\")) ((1 0 0 0) (\"POLYLINE\" \"SEQEND\")) ((1 1) (\"POLYLINE\" \"SEQEND\")) ((1 1 0 0) (\"POLYLINE\" \"VERTEX\" \"SEQEND\")) ((1 0 0) (\"POLYLINE\" \"SEQEND\")) ((1 1 1 1) (\"POLYLINE\" \"VERTEX\" \"VERTEX\" \"SEQEND\")))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (mapcar 'rn (list (list (hd 8) (vx 32) (vx 32) se) (list (hd 8) (vx 0) (vx 32) se) (list (hd 8) se) (list (hd 16) (vx 64) (vx 32) se) (list (hd 0) (vx 32) se) (list (hd 8) (vx 32) '((0 . \"VERTEX\") (70 . 32)) se)))")
      ;; the class of another kind
      (is-fit '("((1 1 1) (\"POLYLINE\" \"VERTEX\" \"SEQEND\"))"
                 "((0 0 0) NIL)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (rn (list '((0 . \"POLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDb2dPolyline\") (70 . 8)) (vx 32) se))")
      ;; the corners and the faces are counted
      (is-fit '("(3 1 ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbFaceRecord\") (10 0.0 0.0 0.0) (40 . 0.0) (41 . 0.0) (42 . 0.0) (70 . 128) (50 . 0.0) (71 . 1) (72 . -2) (73 . 3) (74 . 0)))"
                 "(3 1 ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbFaceRecord\") (10 0.0 0.0 0.0) (40 . 0.0) (41 . 0.0) (42 . 0.0) (70 . 128) (50 . 0.0) (71 . 1) (72 . -2) (73 . 3)))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (progn (entmake '((0 . \"POLYLINE\") (70 . 64) (71 . 9) (72 . 9))) (repeat 3 (entmake (vx 192))) (setq f (entmakex '((0 . \"VERTEX\") (10 0.0 0.0 0.0) (70 . 128) (71 . 1) (72 . -2) (73 . 3) (74 . 0)))) (entmake se) (list (cdr (assoc 71 (entget (entlast)))) (cdr (assoc 72 (entget (entlast)))) (sh f)))")
      ;; no width
      (is-fit "(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDb3dPolyline\") (66 . 1) (10 0.0 0.0 0.0) (70 . 9) (40 . 0.0) (41 . 0.0) (210 0.0 0.0 1.0) (71 . 0) (72 . 0) (73 . 0) (74 . 0) (75 . 0)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbVertex\") (100 . \"AcDb3dPolylineVertex\") (10 1.0 2.0 3.0) (40 . 0.0) (41 . 0.0) (42 . 0.0) (70 . 32) (50 . 0.0) (71 . 0) (72 . 0) (73 . 0) (74 . 0)))"
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (progn (entmake '((0 . \"POLYLINE\") (70 . 9) (40 . 0.5) (41 . 0.5) (39 . 2.0))) (setq v (entmakex (append (vx 32) '((40 . 0.5) (42 . 1.0))))) (entmake se) (list (sh (entlast)) (sh v)))")
      ;; another entity in the run
      (is-fit '("(0 0 1 1)"
                 "(0 1 0 1)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (progn (entmake (hd 8)) (entmake (vx 32)) (mapcar '(lambda (d) (if (entmake d) 1 0)) (list '((0 . \"POINT\") (10 0.0 0.0 0.0)) '((0 . \"POINT\") (10 0.0 0.0 0.0)) se '((0 . \"POINT\") (10 0.0 0.0 0.0)))))")))

(test entmake-of-meshes
  ;; probes/sunset/probe-entmake-solids.lsp and -2
  (%with-fit-checks
      ;; the edges are found from the faces
      (is-fit "((90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0) (94 . 5) (90 . 0) (90 . 1) (90 . 1) (90 . 2) (90 . 0) (90 . 2) (90 . 2) (90 . 3) (90 . 0) (90 . 3) (95 . 5) (140 . 0.0) (140 . 0.0) (140 . 0.0) (140 . 0.0) (140 . 0.0) (90 . 0))"
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (defun me (tl) (sh (entmakex (append '((0 . \"MESH\") (100 . \"AcDbEntity\") (100 . \"AcDbSubDMesh\") (71 . 2) (92 . 4) (10 0.0 0.0 0.0) (10 4.0 0.0 1.0) (10 4.0 3.0 2.0) (10 0.0 3.0 1.0) (93 . 8) (90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0)) tl)))) (cdr (member '(93 . 8) (me nil)))")
      ;; one edge is given
      (is-fit '("((90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0) (94 . 5) (90 . 0) (90 . 1) (90 . 1) (90 . 2) (90 . 0) (90 . 2) (90 . 2) (90 . 3) (90 . 0) (90 . 3) (95 . 5) (140 . 0.0) (140 . 0.0) (140 . 2.0) (140 . 0.0) (140 . 0.0) (90 . 0))"
                 "((90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0) (94 . 1) (90 . 2) (90 . 0) (95 . 1) (140 . 2.0) (90 . 0))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (defun me (tl) (sh (entmakex (append '((0 . \"MESH\") (100 . \"AcDbEntity\") (100 . \"AcDbSubDMesh\") (71 . 2) (92 . 4) (10 0.0 0.0 0.0) (10 4.0 0.0 1.0) (10 4.0 3.0 2.0) (10 0.0 3.0 1.0) (93 . 8) (90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0)) tl)))) (cdr (member '(93 . 8) (me '((94 . 1) (90 . 2) (90 . 0) (95 . 1) (140 . 2.0) (90 . 0)))))")
      ;; wrong counts; what is missing
      (is-fit '("(nil nil nil)"
                 "(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSubDMesh\") (71 . 2) (72 . 0) (91 . 0) (92 . 4) (10 0.0 0.0 0.0) (10 4.0 0.0 1.0) (10 4.0 3.0 2.0) (10 0.0 3.0 1.0) (93 . 8) (90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0) (94 . 1) (90 . 2) (90 . 0) (95 . 1) (140 . 2.0) (90 . 0)) ((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSubDMesh\") (71 . 2) (72 . 0) (91 . 0) (92 . 0) (93 . 0) (94 . 0) (95 . 0) (90 . 0)) NIL)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (defun me (tl) (sh (entmakex (append '((0 . \"MESH\") (100 . \"AcDbEntity\") (100 . \"AcDbSubDMesh\") (71 . 2) (92 . 4) (10 0.0 0.0 0.0) (10 4.0 0.0 1.0) (10 4.0 3.0 2.0) (10 0.0 3.0 1.0) (93 . 8) (90 . 3) (90 . 0) (90 . 1) (90 . 2) (90 . 3) (90 . 2) (90 . 3) (90 . 0)) tl)))) (list (me '((94 . 1) (90 . 2) (90 . 0) (95 . 2) (140 . 2.0) (90 . 0))) (sh (entmakex '((0 . \"MESH\") (92 . 0)))) (sh (entmakex '((0 . \"MESH\") (10 1.0 1.0 1.0)))))")))

(test helices-meshes-and-solids
  ;; probes/sunset/probe-entmake-solids.lsp and -2
  (%with-fit-checks
      ;; a helix with its spline
      (is-fit '("((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSpline\") (210 -0.231 -0.308 0.923) (70 . 8) (71 . 3) (72 . 8) (73 . 4) (74 . 0) (42 . 0.0) (43 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 4.0 0.0 1.0) (10 4.0 3.0 2.0) (10 0.0 3.0 1.0) (100 . \"AcDbHelix\") (90 . 33) (91 . 205) (10 0.0 0.0 0.0) (11 2.0 0.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 0.25) (42 . 1.0) (290 . 1) (280 . 1))"
                 "((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSpline\") (70 . 0) (71 . 3) (72 . 9) (73 . 5) (74 . 0) (42 . 0.0) (43 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.422) (40 . 2.492) (40 . 2.492) (40 . 2.492) (40 . 2.492) (10 2.0 0.0 0.0) (10 1.857 0.45 0.036) (10 1.268 1.204 0.107) (10 0.298 1.19 0.203) (10 0.0 1.0 0.25) (100 . \"AcDbHelix\") (90 . 27) (91 . 1) (10 0.0 0.0 0.0) (11 2.0 0.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 0.25) (42 . 1.0) (290 . 1) (280 . 1))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (rd (sh (entmakex '((0 . \"HELIX\") (100 . \"AcDbEntity\") (100 . \"AcDbSpline\") (71 . 3) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 4.0 0.0 1.0) (10 4.0 3.0 2.0) (10 0.0 3.0 1.0) (100 . \"AcDbHelix\") (11 2.0 0.0 0.0) (40 . 1.0) (41 . 0.25) (280 . 1)))))")
      ;; without
      (is-fit '("nil"
                 "((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSpline\") (70 . 0) (71 . 3) (72 . 15) (73 . 11) (74 . 0) (42 . 0.0) (43 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.177) (40 . 0.399) (40 . 0.693) (40 . 1.069) (40 . 1.531) (40 . 2.085) (40 . 2.729) (40 . 3.467) (40 . 3.467) (40 . 3.467) (40 . 3.467) (10 0.0 0.0 0.0) (10 0.042 0.0 0.042) (10 0.13 0.095 0.142) (10 0.003 0.299 0.267) (10 -0.31 0.301 0.39) (10 -0.568 -0.01 0.513) (10 -0.489 -0.507 0.636) (10 0.014 -0.84 0.76) (10 0.702 -0.683 0.883) (10 0.962 -0.24 0.962) (10 1.0 0.0 1.0) (100 . \"AcDbHelix\") (90 . 27) (91 . 1) (10 0.0 0.0 0.0) (11 0.0 0.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 1.0) (42 . 1.0) (290 . 1) (280 . 0))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (rd (sh (entmakex '((0 . \"HELIX\") (41 . 0.25) (11 1.0 0.0 0.0)))))")
      ;; the command
      (is-fit '("((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSpline\") (70 . 0) (71 . 3) (72 . 12) (73 . 8) (74 . 0) (42 . 0.0) (43 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.445) (40 . 0.445) (40 . 1.196) (40 . 1.196) (40 . 1.885) (40 . 1.885) (40 . 1.885) (40 . 1.885) (10 3.0 1.0 0.0) (10 2.921 0.703 0.079) (10 2.776 0.443 0.157) (10 2.282 -0.101 0.369) (10 1.866 -0.269 0.502) (10 1.163 -0.272 0.756) (10 0.872 -0.138 0.878) (10 0.691 0.049 1.0) (100 . \"AcDbHelix\") (90 . 33) (91 . 205) (10 1.0 1.0 0.0) (11 3.0 1.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 0.3) (42 . 3.333) (290 . 0) (280 . 1))"
                 "((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSpline\") (70 . 0) (71 . 3) (72 . 9) (73 . 5) (74 . 0) (42 . 0.0) (43 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.724) (40 . 3.042) (40 . 3.042) (40 . 3.042) (40 . 3.042) (10 3.0 1.0 0.0) (10 2.857 0.462 0.143) (10 2.107 -0.456 0.431) (10 0.968 -0.237 0.814) (10 0.691 0.049 1.0) (100 . \"AcDbHelix\") (90 . 27) (91 . 1) (10 1.0 1.0 0.0) (11 3.0 1.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 0.3) (42 . 3.333) (290 . 0) (280 . 1))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (progn (command \"_.HELIX\" '(1.0 1.0 0.0) 2.0 1.0 \"_T\" 0.3 \"_W\" \"_CW\" 1.0) (rd (sh (entlast))))")
      ;; the turns stay; the height of a turn; an axis
      (is-fit '("(((90 . 33) (91 . 205) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 2.0) (42 . 0.5) (290 . 1) (280 . 1)) ((90 . 33) (91 . 205) (10 0.0 0.0 0.0) (11 0.0 0.0 -1.0) (12 1.0 0.0 0.0) (40 . 1.0) (41 . 2.0) (42 . 2.0) (290 . 1) (280 . 1)))"
                 "(((90 . 27) (91 . 1) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 0.0 1.0) (40 . 1.0) (41 . 2.0) (42 . 0.5) (290 . 1) (280 . 1)) ((90 . 27) (91 . 1) (10 0.0 0.0 0.0) (11 0.0 1.0 0.0) (12 1.0 0.0 0.0) (40 . 1.0) (41 . 2.0) (42 . 2.0) (290 . 1) (280 . 1)))")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (progn (command \"_.HELIX\" '(0.0 0.0 0.0) 1.0 1.0 \"_T\" 2.0 \"_H\" 0.5) (setq a (rd (cdr (member '(100 . \"AcDbHelix\") (sh (entlast)))))) (command \"_.HELIX\" '(0.0 0.0 0.0) 1.0 1.0 \"_A\" '(4.0 0.0 0.0)) (list a (rd (cdr (member '(100 . \"AcDbHelix\") (sh (entlast)))))))")
      ;; 3DMESH
      (is-fit "(((100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbPolygonMesh\") (66 . 1) (10 0.0 0.0 0.0) (70 . 16) (40 . 0.0) (41 . 0.0) (210 0.0 0.0 1.0) (71 . 2) (72 . 2) (73 . 0) (74 . 0) (75 . 0)) ((0.0 0.0 0.0) 64))"
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (progn (command \"_.3DMESH\" 2 2 '(0.0 0.0 0.0) '(4.0 0.0 1.0) '(0.0 3.0 1.0) '(4.0 3.0 2.0)) (setq e (entlast)) (list (sh e) (mapcar 'cdr (list (assoc 10 (entget (entnext e))) (assoc 70 (entget (entnext e)))))))")
      ;; solids need their data
      (is-fit '("(0 0 1)"
                 "(0 1 1)")
             "(defun sh (e) (if e (vl-remove-if '(lambda (g) (member (car g) '(-1 0 5 67 102 330 410))) (entget e)))) (defun rn (l / n e r) (setq n (entlast) r (mapcar '(lambda (d) (if (entmake d) 1 0)) l)) (list r (if (not (equal n (entlast))) (progn (setq e (entlast) n nil) (while e (setq n (cons (cdr (assoc 0 (entget e))) n) e (entnext e))) (reverse n))))) (defun vx (f) (list '(0 . \"VERTEX\") '(10 1.0 2.0 3.0) (cons 70 f))) (setq se '((0 . \"SEQEND\"))) (defun hd (f) (list '(0 . \"POLYLINE\") (cons 70 f))) (defun rd (x) (mapcar '(lambda (g) (if (= (type (cdr g)) 'REAL) (cons (car g) (/ (fix (+ 0.5 (* 1000.0 (cdr g)))) 1000.0)) (if (listp (cdr g)) (cons (car g) (mapcar '(lambda (v) (/ (fix (+ (if (minusp v) -0.5 0.5) (* 1000.0 v))) 1000.0)) (cdr g))) g))) x)) (mapcar '(lambda (d) (if (entmakex d) 1 0)) '(((0 . \"3DSOLID\") (100 . \"AcDbEntity\") (100 . \"AcDbModelerGeometry\") (70 . 1) (100 . \"AcDb3dSolid\")) ((0 . \"3DSOLID\") (100 . \"AcDbEntity\") (100 . \"AcDbModelerGeometry\") (70 . 1) (1 . \"x\") (100 . \"AcDb3dSolid\")) ((0 . \"REGION\") (100 . \"AcDbEntity\") (100 . \"AcDbModelerGeometry\") (70 . 1) (1 . \"x\"))))")))


(test group-commands
  ;; probes/sunset/probe-group-commands.lsp and -2
  (%with-fit-checks
      ;; Create, Add, Remove, REName, Selectable, Order, Explode
      (is-fit '("(((\"PG\" \"text\" 1 (0 1))) ((\"PG\" \"text\" 1 (0 1 2))) ((\"PG\" \"text\" 1 (1 2))) (\"Q2\") 1 0 nil)"
                 "(((\"PG\" \"text\" 1 (0 1))) ((\"PG\" \"text\" 1 (0 1 2))) ((\"PG\" \"text\" 1 (1 2))) (\"Q2\") 1 0 NIL)")
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (list (progn (command \"_.-GROUP\" \"_C\" \"pg\" \"text\" ea eb \"\") (gs)) (progn (command \"_.-GROUP\" \"_A\" \"PG\" ec \"\") (gs)) (progn (command \"_.-GROUP\" \"_R\" \"PG\" ea \"\") (gs)) (progn (command \"_.-GROUP\" \"_REN\" \"PG\" \"Q2\") (mapcar 'strcase (mapcar 'car (gs)))) (progn (command \"_.-GROUP\" \"_S\" \"Q2\" \"_N\") (caddar (gs))) (progn (command \"_.-GROUP\" \"_S\" \"Q2\" \"_Y\") (caddar (gs))) (progn (command \"_.-GROUP\" \"_E\" \"Q2\") (gs)))")
      ;; without a name; the numbers are not used again
      (is-fit "(((\"*A1\" \"\" 1 (0 1)) (\"*A2\" \"\" 1 (2 3))) ((\"*A2\" \"\" 1 (2 3)) (\"*A3\" \"\" 1 (0))))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (list (progn (g+ \"*\" (list ea eb)) (g+ \"*\" (list ec ed)) (gs)) (progn (command \"_.-GROUP\" \"_E\" \"*A1\") (g+ \"*\" (list ea)) (gs)))")
      ;; a name that is there, a bad one, no entities, an unknown group
      (is-fit "((\"GA\" \"\" 1 (0)))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea)) (g+ \"GA\" (list eb)) (g+ \"GB\" nil) (command \"_.-GROUP\" \"_C\" \"a,b\") (command \"_.-GROUP\" \"_A\" \"NONE\") (gs))")
      ;; an erased entity is not in it; it comes back
      (is-fit "(((\"GA\" \"\" 1 (0 2))) ((\"GA\" \"\" 1 (0 1 2))))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb ec)) (entdel eb) (list (gs) (progn (entdel eb) (gs))))")
      ;; UNGROUP by name
      (is-fit "((\"GB\" \"\" 1 (2)))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb)) (g+ \"GB\" (list ec)) (command \"_.UNGROUP\" \"_N\" \"GA\") (gs))")))

(test commands-take-whole-groups
  ;; probes/sunset/probe-group-commands.lsp and -2
  (%with-fit-checks
      ;; MOVE takes the group of an entity, of a set and of the option Group
      (is-fit "((0.0 0.0 15.0) (0.0 10.0 15.0) (0.0 20.0 0.0) (0.0 30.0 0.0))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb)) (command \"_.MOVE\" ea \"\" o u) (command \"_.MOVE\" (ssadd eb) \"\" o u) (command \"_.MOVE\" \"_G\" \"GA\" \"\" o u) (zs))")
      ;; not with PICKSTYLE 0, nor when it is not selectable
      (is-fit "((0.0 0.0 10.0) (0.0 10.0 0.0) (0.0 20.0 0.0) (0.0 30.0 0.0))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb)) (setvar \"PICKSTYLE\" 0) (command \"_.MOVE\" ea \"\" o u) (setvar \"PICKSTYLE\" 1) (command \"_.-GROUP\" \"_S\" \"GA\" \"_Y\") (command \"_.MOVE\" ea \"\" o u) (command \"_.MOVE\" \"_G\" \"GA\" \"\" ) (zs))")
      ;; Remove takes the group away
      (is-fit "((0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 20.0 5.0) (0.0 30.0 0.0))"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb)) (command \"_.MOVE\" ea ec \"_R\" eb \"\" o u) (zs))")
      ;; ERASE
      (is-fit '("((0 0 1 1) ((\"GA\" \"\" 1 nil)))"
                 "((0 0 1 1) ((\"GA\" \"\" 1 NIL)))")
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb)) (command \"_.ERASE\" ea \"\") (list (mapcar '(lambda (e) (if (entget e) 1 0)) al) (gs)))")
      ;; SSGET at a point and in a window, not with X
      (is-fit "(3 3 3 1 0 1)"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb ec)) (mapcar '(lambda (s) (if s (sslength s) 0)) (list (ssget o) (ssget \"_W\" '(-1.0 -1.0) '(1.0 1.0)) (ssget \"_C\" '(-1.0 -1.0) '(1.0 1.0)) (ssget \"_X\" '((0 . \"POINT\") (10 0.0 0.0 0.0))) (ssget o '((0 . \"LINE\"))) (progn (setvar \"PICKSTYLE\" 0) (ssget o)))))")))

(test copies-of-groups-are-groups
  ;; probes/sunset/probe-group-commands.lsp and -2
  (%with-fit-checks
      ;; COPY, MIRROR and -ARRAY make groups of the copies
      (is-fit '("(((\"*A1\" \"\" 1 (4 5)) (\"GA\" \"text\" 1 (0 1))) 5 ((0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 20.0 0.0) (0.0 30.0 0.0) (1.0 0.0 0.0) (1.0 10.0 0.0) (1.0 20.0 0.0) (10.0 0.0 0.0) (10.0 10.0 0.0) (5.0 0.0 0.0) (5.0 10.0 0.0) (10.0 0.0 0.0) (10.0 10.0 0.0)))"
                 "(((\"*A1\" \"text\" 1 (4 5)) (\"GA\" \"text\" 1 (0 1))) 5 ((0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 20.0 0.0) (0.0 30.0 0.0) (1.0 0.0 0.0) (1.0 10.0 0.0) (1.0 20.0 0.0) (10.0 0.0 0.0) (10.0 10.0 0.0) (5.0 0.0 0.0) (5.0 10.0 0.0) (10.0 0.0 0.0) (10.0 10.0 0.0)))")
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (command \"_.-GROUP\" \"_C\" \"GA\" \"text\" ea eb \"\") (command \"_.COPY\" ea ec \"\" o '(1.0 0.0 0.0)) (setq al (append al (list (setq e (entnext ed)) (setq e (entnext e)) (setq e (entnext e))))) (setq a (gs)) (command \"_.MIRROR\" ea \"\" '(5.0 0.0) '(5.0 1.0) \"_N\") (command \"_.-ARRAY\" ea \"\" \"_R\" 1 3 5.0) (list a (length (gs)) (zs)))")
      ;; not of some of its entities
      (is-fit "1"
             "(setvar \"CMDECHO\" 0) (defun gn (e / k n) (setq n 0 k nil) (foreach x al (if (equal x e) (setq k n)) (setq n (1+ n))) k) (defun gs (/ d r g) (setq d (dictsearch (namedobjdict) \"ACAD_GROUP\") r nil) (while d (if (= (caar d) 3) (progn (setq g (entget (cdadr d)) r (cons (list (cdar d) (cdr (assoc 300 g)) (cdr (assoc 71 g)) (mapcar '(lambda (p) (gn (cdr p))) (vl-remove-if-not '(lambda (p) (= (car p) 340)) g))) r) d (cdr d)))) (setq d (cdr d))) (reverse r)) (defun zs (/ r e) (setq r nil e (car al)) (while e (setq r (cons (cdr (assoc 10 (entget e))) r) e (entnext e))) (reverse r)) (setq al (mapcar '(lambda (y) (entmakex (list '(0 . \"POINT\") (list 10 0.0 y 0.0)))) '(0.0 10.0 20.0 30.0)) o '(0.0 0.0 0.0) u '(0.0 0.0 5.0)) (setq ea (car al) eb (cadr al) ec (caddr al) ed (cadddr al)) (defun g+ (n l) (apply 'command (append (list \"_.-GROUP\" \"_C\" n \"\") l (list \"\")))) (progn (g+ \"GA\" (list ea eb)) (setvar \"PICKSTYLE\" 0) (command \"_.COPY\" ea \"\" o '(1.0 0.0 0.0)) (length (gs)))")))

(test special-forms-as-functions
  ;; probes/sunset/probe-special-forms-as-functions.lsp
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (loop for (expected source)
            in '(("((1 2) 1 2)" "(list (mapcar 'set '(xa xb) '(1 2)) xa xb)")
                 ("(3 3)" "(list (apply 'set '(xa 3)) xa)")
                 ("(1 2)" "(mapcar set '(xa xb) '(1 2))")
                 ;; the variable of the caller, not a global one
                 ("(4 nil)" "(defun f (/ xa) (mapcar 'set '(xa) '(4)) xa) (list (f) xa)")
                 ("ERR" "(apply 'set '(xa))")
                 ("ERR" "(apply 'set '(xa 1 xb 2))")
                 ("(T nil T T)" "(list (apply 'and '(1 2)) (apply 'and '(1 nil)) (apply 'and nil) (apply 'and '(p q)))")
                 ("(T nil nil)" "(list (apply 'or '(nil 2)) (apply 'or '(nil nil)) (apply 'or nil))")
                 ("((T nil) (T nil))" "(list (mapcar 'and '(1 nil) '(1 1)) (mapcar 'or '(1 nil) '(nil nil)))")
                 ("ERR" "(mapcar 'setq '(xa) '(1))"))
          do (is (string-equal expected (%activex-print dialect source)) "~A: ~A" dialect source))))

(test commands-over-several-calls
  ;; probes/sunset/probe-command-over-calls.lsp
  (%with-fit-checks
      ;; PLINE point by point
      (is-fit "(((1 \"PLINE\") ((1 \"PLINE\") 0) ((1 \"PLINE\") 1) ((1 \"PLINE\") 1)) (0 \"\") 1 3)"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.PLINE\") (setq r (list (st))) (foreach p '((0.0 0.0) (1.0 0.0) (1.0 1.0)) (command p) (setq r (cons (list (st) (nb)) r))) (command \"\") (list (reverse r) (st) (nb) (pts)))")
      ;; LINE, a bad word, Close
      (is-fit "((1 \"LINE\") (0 \"\") 3)"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.LINE\" '(0.0 0.0) '(1.0 0.0)) (command \"foo\") (setq r (st)) (command '(1.0 1.0)) (command \"_C\") (list r (st) (nb)))")
      ;; the options of -LAYER
      (is-fit "((1 \"-LAYER\") (0 \"\") 3 \"OC1\")"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.-LAYER\") (command \"_M\" \"OC1\") (command \"_C\" \"3\") (command \"\") (setq r (st)) (command \"\") (list r (st) (cdr (assoc 62 (tblsearch \"LAYER\" \"OC1\"))) (getvar \"CLAYER\")))")
      ;; cancelled, and by a new command
      (is-fit "(((0 \"\") 1) (0 \"\") 3)"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.LINE\" '(0.0 0.0) '(1.0 0.0)) (command) (setq r (list (st) (nb))) (command \"_.PLINE\" '(0.0 0.0) '(1.0 0.0)) (command \"_.CIRCLE\" '(0.0 0.0) 1.0) (list r (st) (nb)))")
      ;; a loop until it ends; SETVAR in between
      (is-fit "(1 1 3)"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.PLINE\" '(0.0 0.0) '(1.0 0.0)) (setvar \"CMDECHO\" 1) (command '(2.0 0.0)) (while (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command \"\")) (list (getvar \"CMDECHO\") (nb) (pts)))")
      ;; Undo in PLINE and LINE
      (is-fit "(3 2)"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.PLINE\" '(0.0 0.0) '(1.0 0.0) '(2.0 0.0)) (command \"_U\") (command '(1.0 1.0)) (command \"\") (setq r (pts)) (command \"_.LINE\" '(0.0 0.0) '(1.0 0.0) '(2.0 0.0) \"_U\" \"\") (list r (nb)))")
      ;; one U takes all of it back
      (is-fit "(1 0)"
             "(setvar \"CMDECHO\" 0) (defun st () (list (logand 1 (getvar \"CMDACTIVE\")) (getvar \"CMDNAMES\"))) (defun pts () (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget (entlast))))) (defun nb (/ e n) (setq e (if e0 (entnext e0) (entnext)) n 0) (while e (setq n (1+ n) e (entnext e))) n) (setq e0 (entlast)) (progn (command \"_.PLINE\") (foreach p '((0.0 0.0) (1.0 0.0) (1.0 1.0)) (command p)) (command \"\") (setq r (nb)) (command \"_.U\") (list r (nb)))")))

(test layer-command-options
  ;; probes/sunset/probe-layer-command.lsp
  (%with-fit-checks
      ;; RETURN is the current layer for Color, Ltype, LWeight, Plot, TRansparency
      (is-fit '("((3 0 \"HIDDEN\" 25 0 nil (\"AcCmTransparency\" (1071 . 33554559))) (7 0 \"Continuous\" -3 1 nil) 0)"
                 "((3 0 \"HIDDEN\" 25 0 NIL (\"AcCmTransparency\" (1071 . 33554559))) (7 0 \"Continuous\" -3 1 NIL) 0)")
             "(setvar \"CMDECHO\" 0) (defun la (n / d) (setq d (entget (tblobjname \"LAYER\" n) '(\"*\"))) (append (mapcar '(lambda (c) (cdr (assoc c d))) '(62 70 6 370 290 420)) (cdr (assoc -3 d)))) (defun st () (logand 1 (getvar \"CMDACTIVE\"))) (command \"_.-LAYER\" \"_N\" \"LA,LB\" \"_S\" \"LA\" \"\") (progn (command \"_.-LAYER\" \"_C\" 3 \"\" \"_L\" \"HIDDEN\" \"\" \"_LW\" 0.27 \"\" \"_P\" \"_N\" \"\" \"_TR\" 50 \"\" \"\") (list (la \"LA\") (la \"LB\") (st)))")
      ;; names, lists and patterns
      (is-fit '("((1 0 \"Continuous\" -3 1 nil) (1 4 \"Continuous\" -3 1 nil (\"AcAecLayerStandard\" (1000 . \"\") (1000 . \"words\"))) nil)"
                 "((1 0 \"Continuous\" -3 1 NIL) (1 4 \"Continuous\" -3 1 NIL (\"AcAecLayerStandard\" (1000 . \"\") (1000 . \"words\"))) NIL)")
             "(setvar \"CMDECHO\" 0) (defun la (n / d) (setq d (entget (tblobjname \"LAYER\" n) '(\"*\"))) (append (mapcar '(lambda (c) (cdr (assoc c d))) '(62 70 6 370 290 420)) (cdr (assoc -3 d)))) (defun st () (logand 1 (getvar \"CMDACTIVE\"))) (command \"_.-LAYER\" \"_N\" \"LA,LB\" \"_S\" \"LA\" \"\") (progn (command \"_.-LAYER\" \"_C\" \"_red\" \"LA,LB\" \"_LW\" \"_Default\" \"L*\" \"_LO\" \"LB\" \"_D\" \"words\" \"LB\" \"_C\" 5 \"NONE\" \"\") (list (la \"LA\") (la \"LB\") (tblsearch \"LAYER\" \"NONE\")))")
      ;; true color, and a layer that is off
      (is-fit '("((-168 0 \"Continuous\" -3 1 660510) (-5 0 \"Continuous\" -3 1 nil))"
                 "((-168 0 \"Continuous\" -3 1 660510) (-5 0 \"Continuous\" -3 1 NIL))")
             "(setvar \"CMDECHO\" 0) (defun la (n / d) (setq d (entget (tblobjname \"LAYER\" n) '(\"*\"))) (append (mapcar '(lambda (c) (cdr (assoc c d))) '(62 70 6 370 290 420)) (cdr (assoc -3 d)))) (defun st () (logand 1 (getvar \"CMDACTIVE\"))) (command \"_.-LAYER\" \"_N\" \"LA,LB\" \"_S\" \"LA\" \"\") (progn (command \"_.-LAYER\" \"_OFF\" \"LB\" \"_C\" \"_T\" \"10,20,30\" \"LB\" \"\") (setq r (la \"LB\")) (command \"_.-LAYER\" \"_C\" 5 \"LB\" \"\") (list r (la \"LB\")))")
      ;; refused values are asked again
      (is-fit '("((4 0 \"Continuous\" -3 1 nil) (7 4 \"Continuous\" -3 1 nil) 0)"
                 "((4 0 \"Continuous\" -3 1 NIL) (7 4 \"Continuous\" -3 1 NIL) 0)")
             "(setvar \"CMDECHO\" 0) (defun la (n / d) (setq d (entget (tblobjname \"LAYER\" n) '(\"*\"))) (append (mapcar '(lambda (c) (cdr (assoc c d))) '(62 70 6 370 290 420)) (cdr (assoc -3 d)))) (defun st () (logand 1 (getvar \"CMDACTIVE\"))) (command \"_.-LAYER\" \"_N\" \"LA,LB\" \"_S\" \"LA\" \"\") (progn (command \"_.-LAYER\" \"_C\" 256 0 4 \"\" \"_L\" \"BYLAYER\" \"NOSUCH\" \"Continuous\" \"\" \"_LO\" \"\" \"LB\" \"\") (list (la \"LA\") (la \"LB\") (st)))")
      ;; the current one: Freeze refused, OFF asks; Set and Make of a frozen one
      (is-fit '("((7 0 \"Continuous\" -3 1 nil) (-7 0 \"Continuous\" -3 1 nil) (7 1 \"Continuous\" -3 1 nil) \"LA\")"
                 "((7 0 \"Continuous\" -3 1 NIL) (-7 0 \"Continuous\" -3 1 NIL) (7 1 \"Continuous\" -3 1 NIL) \"LA\")")
             "(setvar \"CMDECHO\" 0) (defun la (n / d) (setq d (entget (tblobjname \"LAYER\" n) '(\"*\"))) (append (mapcar '(lambda (c) (cdr (assoc c d))) '(62 70 6 370 290 420)) (cdr (assoc -3 d)))) (defun st () (logand 1 (getvar \"CMDACTIVE\"))) (command \"_.-LAYER\" \"_N\" \"LA,LB\" \"_S\" \"LA\" \"\") (progn (command \"_.-LAYER\" \"_F\" \"LA\" \"_OFF\" \"LA\" \"_N\" \"\") (setq r (la \"LA\")) (command \"_.-LAYER\" \"_OFF\" \"LA\" \"_Y\" \"_F\" \"LB\" \"_S\" \"LB\" \"_M\" \"LB\" \"\") (list r (la \"LA\") (la \"LB\") (getvar \"CLAYER\")))")
      ;; Rename; Make turns on
      (is-fit '("(nil (7 0 \"Continuous\" -3 1 nil) \"LC\")"
                 "(NIL (7 0 \"Continuous\" -3 1 NIL) \"LC\")")
             "(setvar \"CMDECHO\" 0) (defun la (n / d) (setq d (entget (tblobjname \"LAYER\" n) '(\"*\"))) (append (mapcar '(lambda (c) (cdr (assoc c d))) '(62 70 6 370 290 420)) (cdr (assoc -3 d)))) (defun st () (logand 1 (getvar \"CMDACTIVE\"))) (command \"_.-LAYER\" \"_N\" \"LA,LB\" \"_S\" \"LA\" \"\") (progn (command \"_.-LAYER\" \"_R\" \"LB\" \"LC\" \"_OFF\" \"LC\" \"_M\" \"LC\" \"\") (list (tblsearch \"LAYER\" \"LB\") (la \"LC\") (getvar \"CLAYER\")))")))

(test entmake-takes-the-current-properties
  ;; probes/sunset/probe-current-properties.lsp and -2
  (%with-fit-checks
      ;; entmake: a line, a point, a text
      (is-fit '("((\"LINE\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"POINT\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"TEXT\" 3 nil \"DASHED\" 2.0 50 33554559 4.0))"
                 "((\"LINE\" 3 NIL \"DASHED\" 2.0 50 33554559 4.0) (\"POINT\" 3 NIL \"DASHED\" 2.0 50 33554559 NIL) (\"TEXT\" 3 NIL \"DASHED\" 2.0 50 33554559 NIL))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (em (list li '((0 . \"POINT\") (10 0.0 0.0 0.0)) '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"x\"))))")
      ;; the parts of a polyline
      (is-fit '("((\"POLYLINE\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"VERTEX\" 3 nil \"DASHED\" 2.0 50 33554559 nil) (\"VERTEX\" 1 nil \"DASHED\" 2.0 50 33554559 nil) (\"SEQEND\" 3 nil \"DASHED\" 2.0 50 nil nil))"
                 "((\"POLYLINE\" 3 NIL \"DASHED\" 2.0 50 33554559 4.0) (\"VERTEX\" 3 NIL \"DASHED\" 2.0 50 33554559 NIL) (\"VERTEX\" 1 NIL \"DASHED\" 2.0 50 33554559 NIL) (\"SEQEND\" 3 NIL \"DASHED\" 2.0 50 33554559 NIL))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (em '(((0 . \"POLYLINE\") (10 0.0 0.0 0.0) (70 . 0)) ((0 . \"VERTEX\") (10 0.0 0.0 0.0)) ((0 . \"VERTEX\") (10 1.0 0.0 0.0) (62 . 1)) ((0 . \"SEQEND\"))))")
      ;; the groups of the data stay; the defaults are not listed
      (is-fit '("((\"LINE\" 1 nil \"DASHED\" 2.0 50 nil 4.0) (\"LINE\" nil nil nil nil nil 33554559 4.0) (\"LINE\" 5 255 \"DASHED\" 2.0 50 33554559 4.0))"
                 "((\"LINE\" 1 NIL \"DASHED\" 2.0 50 NIL 4.0) (\"LINE\" NIL NIL NIL NIL NIL 33554559 4.0) (\"LINE\" 5 255 \"DASHED\" 2.0 50 33554559 4.0))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (em (list (append li '((62 . 1) (440 . 0))) (append li '((62 . 256) (6 . \"ByLayer\") (370 . -1) (48 . 1.0))) (append li '((420 . 255)))))")
      ;; by block, by layer, a true color
      (is-fit '("ERR"
                 "(((\"LINE\" 0 NIL \"ByBlock\" NIL -2 16777216 NIL)) ((\"LINE\" 168 660510 NIL NIL -3 33554687 NIL)) ((\"LINE\" NIL NIL NIL NIL NIL NIL NIL)) \"ByLayer\" -1)")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (list (progn (sv '(\"BYBLOCK\" \"BYBLOCK\" 1.0 -2 \"BYBLOCK\" 0.0)) (em (list li))) (progn (sv '(\"RGB:10,20,30\" \"BYLAYER\" 1.0 -3 0 0.0)) (em (list li))) (progn (sv '(\"BYLAYER\" \"BYLAYER\" 1.0 -1 \"BYLAYER\" 0.0)) (em (list li))) (getvar \"CELTYPE\") (getvar \"CETRANSPARENCY\"))")))

(test commands-take-the-current-properties
  ;; probes/sunset/probe-current-properties.lsp and -2
  (%with-fit-checks
      ;; commands that draw
      (is-fit '("((\"LINE\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"CIRCLE\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"POINT\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"LWPOLYLINE\" 3 nil \"DASHED\" 2.0 50 33554559 4.0) (\"TEXT\" 3 nil \"DASHED\" 2.0 50 33554559 nil) (\"LWPOLYLINE\" 3 nil \"DASHED\" 2.0 50 33554559 4.0))"
                 "((\"LINE\" 3 NIL \"DASHED\" 2.0 50 33554559 4.0) (\"CIRCLE\" 3 NIL \"DASHED\" 2.0 50 33554559 4.0) (\"POINT\" 3 NIL \"DASHED\" 2.0 50 33554559 4.0) (\"LWPOLYLINE\" 3 NIL \"DASHED\" 2.0 50 33554559 4.0) (\"TEXT\" 3 NIL \"DASHED\" 2.0 50 33554559 NIL) (\"LWPOLYLINE\" 3 NIL \"DASHED\" 2.0 50 33554559 0.0))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (append (cm '(\"_.LINE\" (0.0 0.0) (1.0 0.0) \"\")) (cm '(\"_.CIRCLE\" (0.0 0.0) 1.0)) (cm '(\"_.POINT\" (0.0 0.0))) (cm '(\"_.PLINE\" (0.0 0.0) (1.0 0.0) \"\")) (cm '(\"_.TEXT\" (0.0 0.0) 1.0 0.0 \"x\")) (cm '(\"_.DONUT\" 1.0 2.0 (0.0 0.0) \"\")))")
      ;; copies keep their own
      (is-fit '("((\"LINE\" nil nil nil nil nil 33554559 nil) (\"LINE\" nil nil nil nil nil 33554559 nil))"
                 "((\"LINE\" NIL NIL NIL NIL NIL NIL NIL) (\"LINE\" NIL NIL NIL NIL NIL NIL NIL))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (append (cm (list \"_.COPY\" old \"\" '(0.0 0.0) '(1.0 0.0) \"\")) (cm (list \"_.MIRROR\" old \"\" '(0.0 0.0) '(1.0 0.0) \"_N\")))")
      ;; the elevation
      (is-fit "(7.0 1.0 7.0 7.0)"
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (progn (setvar \"ELEVATION\" 7.0) (mapcar '(lambda (l / d) (cm l) (setq d (entget (entlast))) (cond ((cdr (assoc 38 d))) (T (cadddr (assoc 10 d))))) '((\"_.LINE\" (0.0 0.0) (1.0 0.0) \"\") (\"_.LINE\" (0.0 0.0 1.0) (1.0 0.0) \"\") (\"_.ARC\" (0.0 0.0) (1.0 1.0) (2.0 0.0)) (\"_.PLINE\" (0.0 0.0) (1.0 0.0) \"\"))))")
      ;; ActiveX: no thickness
      (is-fit '("((\"LINE\" 3 nil \"DASHED\" 2.0 50 33554559 nil) (\"LINE\" nil nil nil nil nil 33554559 nil))"
                 "((\"LINE\" 3 NIL \"DASHED\" 2.0 50 33554559 NIL) (\"LINE\" NIL NIL NIL NIL NIL NIL NIL))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (progn (setq e0 (entlast) ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object)))) (vla-addline ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0)) (vla-copy (vlax-ename->vla-object old)) (nw))")
      ;; the arc of FILLET has what the lines share
      (is-fit '("((\"ARC\" 1 nil nil nil nil 33554559 nil))"
                 "((\"ARC\" 1 NIL NIL NIL NIL NIL NIL))")
             "(setvar \"CMDECHO\" 0) (defun pr (e / d) (setq d (entget e)) (cons (cdr (assoc 0 d)) (mapcar '(lambda (c) (cdr (assoc c d))) '(62 420 6 48 370 440 39)))) (defun nw (/ e r) (setq e (entnext e0)) (while e (setq r (cons (pr e) r) e (entnext e))) (reverse r)) (defun em (l) (setq e0 (entlast)) (mapcar 'entmake l) (nw)) (defun cm (l) (setq e0 (entlast)) (apply 'command l) (nw)) (defun sv (l) (mapcar 'setvar '(\"CECOLOR\" \"CELTYPE\" \"CELTSCALE\" \"CELWEIGHT\" \"CETRANSPARENCY\" \"THICKNESS\") l)) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq old (entmakex '((0 . \"LINE\") (10 90.0 90.0 0.0) (11 91.0 90.0 0.0)))) (sv '(\"3\" \"DASHED\" 2.0 50 50 4.0)) (setq li '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (progn (setq a (entmakex (append li '((62 . 1) (6 . \"ByLayer\") (48 . 1.0) (370 . 0) (440 . 0)))) b (entmakex '((0 . \"LINE\") (62 . 1) (370 . 5) (10 0.0 0.0 0.0) (11 0.0 1.0 0.0)))) (setvar \"FILLETRAD\" 0.1) (setq e0 (entlast)) (command \"_.FILLET\" (list a '(0.5 0.0)) (list b '(0.0 0.5))) (nw))")))

(test commands-that-set-variables
  ;; probes/sunset/probe-everyday-commands.lsp and -2
  (%with-fit-checks
      ;; the color
      (is-fit "(\"3\" \"1\" \"RGB:10,20,30\" \"BYLAYER\")"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (mapcar '(lambda (l) (apply 'command l) (getvar \"CECOLOR\")) '((\"_.-COLOR\" \"3\") (\"_.COLOR\" \"_red\") (\"_.-COLOR\" \"_T\" \"10,20,30\") (\"_.-COLOR\" \"foo\" \"_BYLAYER\")))")
      ;; system variables by their names and SETVAR
      (is-fit "(1 0 3 2.0 2.0)"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.PDMODE\" 3) (command \"_.LTSCALE\" 2.0) (command \"_.SETVAR\" \"PDSIZE\" 2.0) (command \"_.SETVAR\" \"NOSUCH\" 1) (command \"_.PDMODE\" \"foo\") (setq r (logand 1 (getvar \"CMDACTIVE\"))) (command \"\") (list r (logand 1 (getvar \"CMDACTIVE\")) (getvar \"PDMODE\") (getvar \"LTSCALE\") (getvar \"PDSIZE\")))")
      ;; ELEV, LIMITS, BASE
      (is-fit "(3.0 0.0 (1.0 2.0) (31.0 41.0) 1 (1.0 2.0 3.0))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.ELEV\" 3.0 2.0) (command \"_.ELEV\" \"\" 0.0) (command \"_.LIMITS\" '(1.0 2.0) '(30.0 40.0)) (command \"_.LIMITS\" \"\" '(31.0 41.0)) (command \"_.LIMITS\" \"_ON\") (command \"_.BASE\" '(1.0 2.0 3.0)) (mapcar 'getvar '(\"ELEVATION\" \"THICKNESS\" \"LIMMIN\" \"LIMMAX\" \"LIMCHECK\" \"INSBASE\")))")
      ;; SNAP, GRID, ORTHO, OSNAP; REGEN and the like ask nothing
      (is-fit "((1 (5.0 5.0) 0 1 3) 0 0 \"LINE\")"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.SNAP\" 5.0) (command \"_.GRID\" \"_OFF\") (command \"_.ORTHO\" \"_ON\") (command \"_.-OSNAP\" \"_END,_MID\") (setq r (mapcar 'getvar '(\"SNAPMODE\" \"SNAPUNIT\" \"GRIDMODE\" \"ORTHOMODE\" \"OSMODE\"))) (command \"_.-OSNAP\" \"_NON\") (command \"_.REGEN\" \"_.REDRAW\" \"_.LINE\" '(0.0 0.0) '(1.0 0.0) \"\") (list r (getvar \"OSMODE\") (logand 1 (getvar \"CMDACTIVE\")) (cdr (assoc 0 (entget (entlast))))))")))

(test commands-on-the-tables
  ;; probes/sunset/probe-everyday-commands.lsp and -2
  (%with-fit-checks
      ;; -STYLE
      (is-fit "(\"S1\" (4 2.5 0.8 0.175 6 \"simplex.shx\" \"\"))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.-STYLE\" \"S1\" \"simplex.shx\" 0.0 0.8 10.0 \"_N\" \"_N\" \"_N\") (command \"_.-STYLE\" \"S1\" \"\" 2.5 \"\" \"\" \"_Y\" \"_Y\" \"_Y\") (list (getvar \"TEXTSTYLE\") (rd (mapcar '(lambda (c) (cdr (assoc c (tblsearch \"STYLE\" \"S1\")))) '(70 40 41 50 71 3 4)))))")
      ;; -RENAME: what refers to them follows
      (is-fit '("((\"INSERT\" \"B2\") (\"LINE\" \"L3\" \"DD\") \"DD\" (\"L2\" \"L3\") nil (\"Continuous\" \"DD\"))"
                 "((\"INSERT\" \"B2\") (\"LINE\" \"L3\" \"DD\") \"DD\" (\"L2\" \"L3\") NIL (\"Continuous\" \"DD\"))")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (command \"_.-LAYER\" \"_N\" \"L1,L2\" \"_L\" \"DASHED\" \"L1\" \"\") (entmake '((0 . \"BLOCK\") (2 . \"B1\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"L1\") (6 . \"DASHED\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"INSERT\") (2 . \"B1\") (10 0.0 0.0 0.0))) (command \"_.-RENAME\" \"_LT\" \"DASHED\" \"DD\") (command \"_.-RENAME\" \"_B\" \"B1\" \"B2\") (command \"_.-RENAME\" \"_LA\" \"L1\" \"L3\") (command \"_.-RENAME\" \"_LA\" \"L2\" \"L3\") (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" \"B2\")))) (list (gs (entlast) '(0 2)) (gs e '(0 8 6)) (cdr (assoc 6 (tblsearch \"LAYER\" \"L3\"))) (member \"L2\" (nm \"LAYER\")) (tblsearch \"BLOCK\" \"B1\") (nm \"LTYPE\")))")
      ;; -PURGE
      (is-fit "((\"0\" \"L2\" \"N1\") (\"0\" \"L2\") (\"0\"))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.-LAYER\" \"_N\" \"L1,L2,M1,N1\" \"\") (command \"_.-PURGE\" \"_LA\" \"L1,M*\" \"_N\") (setq r (nm \"LAYER\")) (command \"_.-PURGE\" \"_LA\" \"*\" \"_Y\" \"_N\" \"_Y\") (setq r (list r (nm \"LAYER\"))) (command \"_.-PURGE\" \"_A\" \"*\" \"_N\") (append r (list (nm \"LAYER\"))))")
      ;; TBLNEXT gives neither the spaces nor ByLayer
      (is-fit '("(nil nil nil)"
                 "(NIL NIL NIL)")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (list (vl-remove-if-not '(lambda (n) (wcmatch n \"`**\")) (nm \"BLOCK\")) (vl-remove-if-not '(lambda (n) (wcmatch (strcase n) \"BY*\")) (nm \"LTYPE\")) (null (tblsearch \"BLOCK\" \"*Model_Space\")))")))

(test faces-texts-attribute-definitions-and-break
  ;; probes/sunset/probe-everyday-commands.lsp and -2
  (%with-fit-checks
      ;; 3DFACE
      (is-fit "((((0.0 0.0 0.0) (1.0 0.0 0.0) (1.0 1.0 0.0) (0.0 1.0 0.0) 4) ((1.0 1.0 0.0) (0.0 1.0 0.0) (0.0 2.0 0.0) (1.0 2.0 0.0) 1)) (((0.0 0.0 0.0) (1.0 0.0 0.0) (1.0 1.0 0.0) (1.0 1.0 0.0) 0)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (list (cm '(\"_.3DFACE\" (0.0 0.0) (1.0 0.0) \"_I\" (1.0 1.0) (0.0 1.0) (0.0 2.0) (1.0 2.0) \"\") '(10 11 12 13 70)) (cm '(\"_.3DFACE\" (0.0 0.0) (1.0 0.0) (1.0 1.0) \"\" \"\") '(10 11 12 13 70)))")
      ;; SOLID goes on; it stays open after three corners
      (is-fit "((((0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0) (1.0 1.0 0.0)) ((0.0 1.0 0.0) (1.0 1.0 0.0) (0.0 2.0 0.0) (0.0 2.0 0.0))) 1 0)"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (list (cm '(\"_.SOLID\" (0.0 0.0) (1.0 0.0) (0.0 1.0) (1.0 1.0) (0.0 2.0) \"\" \"\") '(10 11 12 13)) (progn (command \"_.SOLID\" '(0.0 0.0) '(1.0 0.0) '(0.0 1.0) \"\") (logand 1 (getvar \"CMDACTIVE\"))) (progn (command \"\") (logand 1 (getvar \"CMDACTIVE\"))))")
      ;; TEXT: points, the last values, the next line
      (is-fit "(((0.0 0.0 0.0) 5.0 0.0) ((0.0 0.0 0.0) 2.0 0.927) ((1.0 0.0 0.0) 2.0 0.927) ((3.667 -1.999 0.0) 2.0 0.927 \"d\") 2.0)"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (rd (append (cm '(\"_.TEXT\" (0.0 0.0) (3.0 4.0) 0.0 \"a\") '(10 40 50)) (cm '(\"_.TEXT\" (0.0 0.0) 2.0 (3.0 4.0) \"b\") '(10 40 50)) (cm '(\"_.TEXT\" (1.0 0.0) \"\" \"\" \"c\") '(10 40 50)) (cm '(\"_.-TEXT\" \"\" \"d\") '(10 40 50 1)) (list (getvar \"TEXTSIZE\"))))")
      ;; TEXT in a style with a height
      (is-fit "((\"a\" 2.5 \"S1\"))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (command \"_.-STYLE\" \"S1\" \"simplex.shx\" 2.5 1.0 0.0 \"_N\" \"_N\" \"_N\") (cm '(\"_.TEXT\" (0.0 0.0) 90.0 \"a\") '(1 40 7)))")
      ;; -ATTDEF
      (is-fit '("((\"ATTDEF\" \"v\" \"A B\" \"\" (0.0 0.0 0.0) 1.0 0 0 0) (\"v\" \"T2\" \"\" (1.0 2.0 0.0) 2.0 3 0) (\"v\" \"T3\" \"\" (1.0 -1.332 0.0) 2.0 3 0) 19)"
                 "((\"ATTDEF\" \"v\" \"A B\" \"A B\" (0.0 0.0 0.0) 1.0 0 0 1) (\"v\" \"T2\" \"\" (1.0 2.0 0.0) 2.0 3 1) (\"v\" \"T3\" \"\" (1.0 -1.332 0.0) 2.0 3 1) 19)")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (rd (append (cm '(\"_.-ATTDEF\" \"\" \"a b\" \"\" \"v\" (0.0 0.0) 1.0 0.0) '(0 1 2 3 10 40 70 74 280)) (cm '(\"_.-ATTDEF\" \"_I\" \"_C\" \"\" \"T2\" \"v\" \"foo\" (1.0 2.0) 2.0 0.0) '(1 2 3 10 40 70 280)) (cm '(\"_.-ATTDEF\" \"\" \"T3\" \"v\" \"\") '(1 2 3 10 40 70 280)) (list (getvar \"AFLAGS\"))))")
      ;; BREAK of an entity name and two points
      (is-fit "(((14.0 0.0 0.0) (20.0 0.0 0.0)) ((10.0 0.0 0.0) (12.0 0.0 0.0)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (setq l (entmakex '((0 . \"LINE\") (10 10.0 0.0 0.0) (11 20.0 0.0 0.0)))) (append (cm (list \"_.BREAK\" l '(12.0 0.0) '(14.0 0.0)) '(10 11)) (list (gs l '(10 11)))))")))

(test blocks-linetypes-and-dimension-styles-take-another-name
  ;; %RENAME-FOLLOWED-RECORD
  (%with-fit-checks
      ;; Name of a block, a linetype, a dimension style
      (is-fit '("(\"PC\" nil nil (\"DD\") (\"Continuous\" \"DD\") \"D2\" nil nil)"
                 "(\"PC\" NIL NIL (\"DD\") (\"Continuous\" \"DD\") \"D2\" NIL NIL)")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (progn (vl-load-com) (setq d (vla-get-activedocument (vlax-get-acad-object))) (command \"_.-LINETYPE\" \"_L\" \"DASHED\" \"\" \"\") (setq e (entmakex '((0 . \"LINE\") (6 . \"DASHED\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) b (vla-add (vla-get-blocks d) (vlax-3d-point 0 0 0) \"PB\")) (vla-put-name b \"PC\") (vla-put-name (vla-item (vla-get-linetypes d) \"DASHED\") \"DD\") (vla-put-name (vla-add (vla-get-dimstyles d) \"D1\") \"D2\") (list (vla-get-name b) (null (tblsearch \"BLOCK\" \"PC\")) (tblsearch \"BLOCK\" \"PB\") (gs e '(6)) (nm \"LTYPE\") (cdr (assoc 2 (tblsearch \"DIMSTYLE\" \"D2\"))) (tblsearch \"DIMSTYLE\" \"D1\") (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-name (list b \"*x\")))))")))

(test commands-that-make-dimensions
  ;; probes/sunset/probe-dimension-commands.lsp, -2 and -3
  (%with-fit-checks
      ;; beside the points the line is upright
      (is-fit "((((10.0 8.0 0.0) 0.0 10.0)) (((15.0 5.0 0.0) 1.571 5.0)) (((10.0 6.0 0.0) 0.0 10.0)) (((10.0 2.0 0.0) 0.0 10.0)) (((7.451 9.415 0.0) 0.524 11.16)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (list (cm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) (5.0 8.0)) '(10 50 42)) (cm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) (15.0 2.0)) '(10 50 42)) (cm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) (16.0 6.0)) '(10 50 42)) (cm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) \"_H\" (15.0 2.0)) '(10 50 42)) (cm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) \"_R\" 30.0 (5.0 8.0)) '(10 50 42))))")
      ;; the text, an entity, DIMALIGNED
      (is-fit "(((\"a <>\" 0.785)) (((30.0 0.0 0.0) (-30.0 0.0 0.0) (-30.0 40.0 0.0))) (((7.8 9.4 0.0) (0.0 0.0 0.0) (10.0 5.0 0.0) 11.18 33)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (list (cm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) \"_T\" \"a <>\" \"_A\" 45.0 (5.0 8.0)) '(1 53)) (cm (list \"_.DIMLINEAR\" \"\" (list c1 '(30.0 0.0 0.0)) '(0.0 40.0)) '(13 14 10)) (cm (list \"_.DIMALIGNED\" \"\" (list l1 '(5.0 2.5 0.0)) '(5.0 8.0)) '(10 13 14 42 70))))")
      ;; DIMRADIUS and DIMDIAMETER: the text where it is picked, or as near as it can be
      (is-fit "((((0.0 0.0 0.0) (24.0 18.0 0.0) (48.0 36.0 0.0) 164 30.0)) (((0.0 0.0 0.0) (24.0 18.0 0.0) (8.0 6.0 0.0) 164 30.0)) (((0.0 0.0 0.0) (-24.0 -18.0 0.0) (-12.0 -9.0 0.0) 164 30.0)) (((-24.0 -18.0 0.0) (24.0 18.0 0.0) (48.0 36.0 0.0) 163 60.0)) (((-24.0 -18.0 0.0) (24.0 18.0 0.0) (8.0 6.0 0.0) 163 60.0)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (mapcar '(lambda (x) (cm (list (car x) (list c1 '(30.0 0.0 0.0)) (cadr x)) '(10 15 11 70 42))) '((\"_.DIMRADIUS\" (48.0 36.0)) (\"_.DIMRADIUS\" (8.0 6.0)) (\"_.DIMRADIUS\" (-12.0 -9.0)) (\"_.DIMDIAMETER\" (48.0 36.0)) (\"_.DIMDIAMETER\" (8.0 6.0)))))")
      ;; DIMANGULAR
      (is-fit '("((((0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 0.0) (10.0 5.0 0.0) (7.855 2.508 0.0) 0.464 34)) (((55.0 0.0 0.0) (50.354 4.987 0.0) (50.0 0.0 0.0) (58.279 4.523 0.0) 1.5 37)) (((10.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 0.0) 1.571 37)))"
                 "((((0.0 0.0 0.0) (10.0 5.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (7.855 2.508 0.0) 0.464 34)) (((55.0 0.0 0.0) (50.354 4.987 0.0) (50.0 0.0 0.0) (58.279 4.523 0.0) 1.5 37)) (((10.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 0.0) 1.571 37)))")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (list (cm (list \"_.DIMANGULAR\" (list l1 '(5.0 2.5 0.0)) (list l2 '(5.0 0.0 0.0)) '(8.0 2.0)) '(13 14 15 10 16 42 70)) (cm (list \"_.DIMANGULAR\" (list a1 '(55.0 0.0 0.0)) '(58.0 5.0)) '(13 14 15 10 42 70)) (cm '(\"_.DIMANGULAR\" \"\" (0.0 0.0) (10.0 0.0) (0.0 10.0) (5.0 5.0)) '(13 14 15 42 70))))")
      ;; DIMORDINATE, DIMARC, DIMJOGGED
      (is-fit "((((3.0 4.0 0.0) (5.0 9.0 0.0) 3.0 102)) ((4.0 38)) ((4.0 38)) ((\"ARC_DIMENSION\" (55.0 0.0 0.0) (50.354 4.987 0.0) (50.0 0.0 0.0) 7.5)) ((\"LARGE_RADIAL_DIMENSION\" (0.0 0.0 0.0) (10.0 -9.0 0.0) (29.417 5.883 0.0) 30.0)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (list (cm '(\"_.DIMORDINATE\" (3.0 4.0) (5.0 9.0)) '(13 14 42 70)) (cm '(\"_.DIMORDINATE\" (3.0 4.0) (9.0 5.0)) '(42 70)) (cm '(\"_.DIMORDINATE\" (3.0 4.0) \"_Y\" (5.0 9.0)) '(42 70)) (cm (list \"_.DIMARC\" (list a1 '(55.0 0.0 0.0)) '(58.0 5.0)) '(0 13 14 15 42)) (cm (list \"_.DIMJOGGED\" (list c1 '(30.0 0.0 0.0)) '(10.0 -9.0) '(45.0 9.0) '(20.0 0.0)) '(0 10 13 15 42))))")
      ;; DIMCENTER
      (is-fit "(((48.0 0.0 0.0) (52.0 0.0 0.0)) ((50.0 -2.0 0.0) (50.0 2.0 0.0)) ((48.0 0.0 0.0) (52.0 0.0 0.0)) ((50.0 -2.0 0.0) (50.0 2.0 0.0)) ((46.0 0.0 0.0) (43.0 0.0 0.0)) ((54.0 0.0 0.0) (57.0 0.0 0.0)) ((50.0 -4.0 0.0) (50.0 -7.0 0.0)) ((50.0 4.0 0.0) (50.0 7.0 0.0)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (progn (setvar \"DIMCEN\" 2.0) (setq r (cm (list \"_.DIMCENTER\" (list a1 '(55.0 0.0 0.0))) '(10 11))) (setvar \"DIMCEN\" -2.0) (append r (cm (list \"_.DIMCENTER\" (list a1 '(55.0 0.0 0.0))) '(10 11)))))")))

(test dimensions-that-go-on-and-their-variables
  ;; probes/sunset/probe-dimension-commands.lsp, -2 and -3
  (%with-fit-checks
      ;; DIMCONTINUE and DIMBASELINE after a linear one
      (is-fit '("((((10.0 0.0 0.0) (15.0 0.0 0.0) (15.0 8.0 0.0) 5.0 0.0) ((15.0 0.0 0.0) (22.0 0.0 0.0) (22.0 8.0 0.0) 7.0 0.0)) (((0.0 0.0 0.0) (15.0 2.0 0.0) (8.923 14.154 0.0) 14.311 3.605)))"
                 "((((10.0 0.0 0.0) (15.0 0.0 0.0) (15.0 8.0 0.0) 5.0 0.0) ((15.0 0.0 0.0) (22.0 0.0 0.0) (22.0 8.0 0.0) 7.0 0.0)) (((0.0 0.0 0.0) (15.0 2.0 0.0) (8.923 14.154 0.0) 14.311 0.464)))")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (progn (command \"_.DIMLINEAR\" '(0.0 0.0) '(10.0 0.0) '(5.0 8.0)) (setq r (cm '(\"_.DIMCONTINUE\" (15.0 0.0) (22.0 0.0) \"\" \"\") '(13 14 10 42 50))) (command \"_.DIMALIGNED\" '(0.0 0.0) '(10.0 5.0) '(5.0 8.0)) (setvar \"DIMDLI\" 3.75) (list r (cm '(\"_.DIMBASELINE\" (15.0 2.0) \"_U\" (15.0 2.0) \"\" \"\") '(13 14 10 42 50)))))")
      ;; from the side that is picked
      (is-fit "(((0.0 0.0 0.0) (-6.0 0.0 0.0) 6.0) ((10.0 0.0 0.0) (16.0 0.0 0.0) 6.0))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (progn (command \"_.DIMLINEAR\" '(0.0 0.0) '(10.0 0.0) '(5.0 8.0)) (setq d1 (entlast)) (append (cm (list \"_.DIMCONTINUE\" \"_S\" (list d1 '(0.0 5.0 0.0)) '(-6.0 0.0) \"\" \"\") '(13 14 42)) (cm (list \"_.DIMCONTINUE\" \"\" (list d1 '(9.0 5.0 0.0)) '(16.0 0.0) \"\" \"\") '(13 14 42)))))")
      ;; after an angular one and an ordinate
      (is-fit "(((7.0 7.0 0.0) (0.0 10.0 0.0) (0.0 0.0 0.0) 0.785) ((4.0 5.0 0.0) (8.75 9.0 0.0) 4.0) ((20.0 5.0 0.0) (20.0 9.0 0.0) 20.0))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (progn (setvar \"DIMDLI\" 3.75) (command \"_.DIMANGULAR\" \"\" '(0.0 0.0) '(10.0 0.0) '(7.0 7.0) '(8.0 3.0)) (setq r (cm '(\"_.DIMCONTINUE\" (0.0 10.0) \"\" \"\") '(13 14 15 42))) (command \"_.DIMORDINATE\" '(3.0 4.0) '(5.0 9.0)) (append r (cm '(\"_.DIMCONTINUE\" (4.0 5.0) (20.0 5.0) \"\" \"\") '(13 14 42)))))")
      ;; the variables that are not as in the style go in the entity
      (is-fit "(((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 41) (1040 . 4.0) (1070 . 140) (1040 . 7.0) (1002 . \"}\"))) T)"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (progn (setvar \"DIMTXT\" 7.0) (setvar \"DIMASZ\" 4.0) (command \"_.DIMLINEAR\" '(0.0 0.0) '(10.0 5.0) '(5.0 8.0)) (setq r (cdr (assoc -3 (entget (entlast) '(\"*\"))))) (command \"_.LEADER\" '(0.0 0.0) '(5.0 5.0) \"\" \"\" \"_N\") (list r (equal r (cdr (assoc -3 (entget (entlast) '(\"*\")))))))")
      ;; -DIMSTYLE
      (is-fit '("(\"DS1\" 7.0 T 2.5 \"DS1\" 7.0 \"DS1\" nil 0)"
                 "(\"DS1\" 7.0 T 2.5 \"DS1\" 7.0 \"DS1\" NIL 1)")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (progn (setq s (getvar \"DIMSTYLE\")) (setvar \"DIMTXT\" 7.0) (command \"_.DIMLINEAR\" '(0.0 0.0) '(10.0 5.0) '(5.0 8.0)) (setq d1 (entlast)) (command \"_.-DIMSTYLE\" \"_S\" \"DS1\") (setq r (list (getvar \"DIMSTYLE\") (cdr (assoc 140 (tblsearch \"DIMSTYLE\" \"DS1\"))))) (command \"_.-DIMSTYLE\" \"_R\" s) (setq r (append r (list (= s (getvar \"DIMSTYLE\")) (getvar \"DIMTXT\")))) (command \"_.-DIMSTYLE\" \"_R\" \"ds1\") (command \"_.-DIMSTYLE\" \"_A\" d1 \"\") (append r (list (getvar \"DIMSTYLE\") (getvar \"DIMTXT\") (cdr (assoc 3 (entget d1))) (assoc -3 (entget d1 '(\"*\"))) (progn (command \"_.-DIMSTYLE\" \"_R\" \"NOSUCH\") (logand 1 (getvar \"CMDACTIVE\"))))))")
      ;; DIMEDIT, DIMTEDIT, DIMOVERRIDE
      (is-fit '("((\"n\" (10.0 8.0 0.0) (5.0 9.875 0.0) 32 0.0 0.0 nil) (\"n\" (14.619 8.0 0.0) (9.619 9.875 0.0) 32 1.047 0.0 nil) (\"n\" (10.0 8.0 0.0) (5.0 9.875 0.0) 32 0.0 0.0 nil) (\"n\" (10.0 14.0 0.0) (5.0 14.0 0.0) 160 0.0 0.0 nil) (\"n\" (10.0 14.0 0.0) (4.486 15.875 0.0) 32 0.0 0.0 ((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 280) (1070 . 1) (1002 . \"}\")))) (\"n\" (10.0 14.0 0.0) (4.486 15.875 0.0) 32 0.0 0.0 ((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 280) (1070 . 1) (1002 . \"}\")))) ((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 176) (1070 . 3) (1070 . 271) (1070 . 1) (1070 . 280) (1070 . 1) (1002 . \"}\"))) nil)"
                 "((\"n\" (10.0 8.0 0.0) (5.0 9.875 0.0) 32 0.0 0.0 NIL) (\"n\" (14.619 8.0 0.0) (9.619 9.875 0.0) 32 1.047 0.0 NIL) (\"n\" (10.0 8.0 0.0) (5.0 9.875 0.0) 32 0.0 0.0 NIL) (\"n\" (10.0 14.0 0.0) (5.0 14.0 0.0) 160 0.0 0.0 NIL) (\"n\" (10.0 14.0 0.0) (4.486 15.875 0.0) 32 0.0 0.0 ((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 280) (1070 . 1) (1002 . \"}\")))) (\"n\" (10.0 14.0 0.0) (4.486 15.875 0.0) 32 0.0 0.0 ((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 280) (1070 . 1) (1002 . \"}\")))) ((\"ACAD\" (1000 . \"DSTYLE\") (1002 . \"{\") (1070 . 176) (1070 . 3) (1070 . 271) (1070 . 1) (1070 . 280) (1070 . 1) (1002 . \"}\"))) NIL)")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (progn (command \"_.DIMLINEAR\" '(0.0 0.0) '(10.0 0.0) '(5.0 8.0)) (setq d1 (entlast)) (defun ed (x) (apply 'command x) (append (gs d1 '(1 10 11 70 52 53)) (list (cdr (assoc -3 (entget d1 '(\"*\"))))))) (list (ed (list \"_.DIMEDIT\" \"_N\" \"n\" d1 \"\")) (ed (list \"_.DIMEDIT\" \"_O\" d1 \"\" 60.0)) (ed (list \"_.DIMEDIT\" \"_O\" d1 \"\" \"\")) (ed (list \"_.DIMTEDIT\" d1 '(5.0 14.0))) (ed (list \"_.DIMTEDIT\" d1 \"_L\")) (ed (list \"_.DIMEDIT\" \"_H\" d1 \"\")) (last (ed (list \"_.DIMOVERRIDE\" \"DIMDEC\" 1 \"NOSUCH\" \"DIMCLRD\" 3 \"\" d1 \"\"))) (last (ed (list \"_.DIMOVERRIDE\" \"_C\" d1 \"\"))))))")))

(test leaders-are-made-by-the-command
  ;; probes/sunset/probe-dimension-commands.lsp, -2 and -3
  (%with-fit-checks
      ;; the text at the end, the horizontal piece
      (is-fit '("((((0 . \"LEADER\") (71 . 1) (73 . 0) (74 . 0) (75 . 1) (10 0.0 0.0 0.0) (10 2.5 5.0 0.0) (10 5.0 5.0 0.0)) ((0 . \"MTEXT\") (10 5.625 5.625 0.0) (71 . 7) (1 . \"words\") (73 . 1))) (((0 . \"LEADER\") (71 . 1) (73 . 0) (74 . 1) (75 . 1) (10 0.0 0.0 0.0) (10 -2.5 5.0 0.0) (10 -5.0 5.0 0.0)) ((0 . \"MTEXT\") (10 -5.625 5.625 0.0) (71 . 9) (1 . \"one\\\\Ptwo\") (73 . 1))) (((0 . \"LEADER\") (71 . 1) (73 . 0) (74 . 0) (75 . 0) (10 0.0 0.0 0.0) (10 5.0 5.0 0.0) (10 15.0 7.0 0.0)) ((0 . \"MTEXT\") (10 15.625 7.625 0.0) (71 . 7) (1 . \"words\") (73 . 1))))"
                 "((((0 . \"LEADER\") (71 . 1) (73 . 0) (74 . 0) (75 . 1) (10 0.0 0.0 0.0) (10 2.5 5.0 0.0) (10 5.0 5.0 0.0)) ((0 . \"MTEXT\") (10 5.625 5.625 0.0) (71 . 7) (1 . \"words\") (73 . 1) (75 . 0))) (((0 . \"LEADER\") (71 . 1) (73 . 0) (74 . 1) (75 . 1) (10 0.0 0.0 0.0) (10 -2.5 5.0 0.0) (10 -5.0 5.0 0.0)) ((0 . \"MTEXT\") (10 -5.625 5.625 0.0) (71 . 9) (1 . \"one\\\\Ptwo\") (73 . 1) (75 . 0))) (((0 . \"LEADER\") (71 . 1) (73 . 0) (74 . 0) (75 . 0) (10 0.0 0.0 0.0) (10 5.0 5.0 0.0) (10 15.0 7.0 0.0)) ((0 . \"MTEXT\") (10 15.625 7.625 0.0) (71 . 7) (1 . \"words\") (73 . 1) (75 . 0))))")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (rd (progn (setvar \"DIMTAD\" 1) (setvar \"DIMGAP\" 0.625) (defun ld (x) (mapcar '(lambda (e) (vl-remove-if-not '(lambda (g) (member (car g) '(0 10 71 73 74 75 1))) e)) (progn (setq e0 (entlast)) (apply 'command x) (setq e e0 r nil) (while (setq e (entnext e)) (setq r (cons (entget e) r))) (reverse r)))) (list (ld '(\"_.LEADER\" (0.0 0.0) (5.0 5.0) \"\" \"words\" \"\")) (ld '(\"_.LEADER\" (0.0 0.0) (-5.0 5.0) \"\" \"one\" \"two\" \"\")) (ld '(\"_.LEADER\" (0.0 0.0) (5.0 5.0) (9.0 5.0) \"_U\" (15.0 7.0) \"_A\" \"words\" \"\")))))")
      ;; no text, no arrowhead; it stays open
      (is-fit '("(((\"LEADER\" 0 0 0 1 3) (\"MTEXT\" 7 1 nil nil nil)) 1 (((3)) 1))"
                 "(((\"LEADER\" 0 3 1 0 2)) 0 (((2)) 1))")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (list (cm '(\"_.LEADER\" (0.0 0.0) (5.0 5.0) \"_F\" \"_N\" \"\" \"\" \"\" \"_N\") '(0 71 73 74 75 76)) (getvar \"CMDACTIVE\") (progn (setq r (cm '(\"_.LEADER\" (0.0 0.0) (5.0 5.0) \"_F\" \"_N\" (9.0 1.0) \"\") '(76))) (setq r (list r (logand 1 (getvar \"CMDACTIVE\")))) (command) r))")
      ;; the text is the 340 of the leader
      (is-fit "T"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (progn (setq e0 (entlast)) (command \"_.LEADER\" '(0.0 0.0) '(5.0 5.0) \"\" \"words\" \"\") (eq (cdr (assoc 340 (entget (entnext e0)))) (entlast)))")))

(test views-and-the-other-way-round
  ;; probes/sunset/probe-dimension-commands.lsp, -2 and -3
  (%with-fit-checks
      ;; -VIEW
      (is-fit '("(((5.0 2.5 0.0) 5.0 10.0) (\"V1\" \"V2\") (5.0 2.5) T (0.0 -1.0 0.0) (0.0 0.0 1.0) 1 nil)"
                 "(((5.0 2.5 0.0) 5.0 10.0) (\"V1\" \"V2\") (5.0 2.5) T (0.0 -1.0 0.0) (0.0 0.0 1.0) 1 NIL)")
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (progn (command \"_.-VIEW\" \"_W\" \"V1\" '(0.0 0.0) '(10.0 5.0)) (command \"_.-VIEW\" \"_S\" \"V2\") (setq r (list (gs (tblobjname \"VIEW\" \"V1\") '(10 40 41)) (nm \"VIEW\"))) (command \"_.-VIEW\" \"_R\" \"V1\") (setq r (append r (list (mapcar 'float (list (car (getvar \"VIEWCTR\")) (cadr (getvar \"VIEWCTR\")))) (<= 5.0 (getvar \"VIEWSIZE\"))))) (command \"_.-VIEW\" \"_O\" \"_F\") (setq r (append r (list (getvar \"VIEWDIR\")))) (command \"_.-VIEW\" \"_TOP\") (setq r (append r (list (getvar \"VIEWDIR\")))) (command \"_.-VIEW\" \"_R\" \"NOSUCH\") (setq r (append r (list (logand 1 (getvar \"CMDACTIVE\"))))) (command) (command \"_.-VIEW\" \"_D\" \"V1,V2\") (append r (list (nm \"VIEW\"))))")
      ;; REVERSE
      (is-fit "(((10.0 5.0 0.0) (0.0 0.0 0.0)) (0.0 1.5) ((10 1.0 1.0) (42 . -0.25) (10 1.0 0.0) (42 . -0.5) (10 0.0 0.0) (42 . 1.0)))"
             "(setvar \"CMDECHO\" 0) (defun gs (e l) (mapcar '(lambda (c) (cdr (assoc c (entget e)))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun cm (x l) (setq e0 (entlast)) (apply 'command x) (nw l)) (defun nm (k / d r) (setq d (tblnext k T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext k))) (vl-sort r '<)) (defun rd (x) (if (listp x) (mapcar 'rd x) (if (= (type x) 'REAL) (/ (fix (+ 0.5 (* 1000.0 x))) 1000.0) x))) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun dm (x) (cm x '(10 11 13 14 15 16 42 50 53 70 1))) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 30.0))) a1 (entmakex '((0 . \"ARC\") (10 50.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 1.5)))) (progn (setq p (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 0.5) (10 1.0 0.0) (42 . 0.25) (10 1.0 1.0) (42 . -1.0)))) (command \"_.REVERSE\" p l1 a1 \"\") (list (gs l1 '(10 11)) (gs a1 '(50 51)) (vl-remove-if-not '(lambda (g) (member (car g) '(10 42))) (entget p))))")))

(test a-command-takes-one-token-a-call
  ;; probes/sunset/probe-command-over-calls.lsp, on AutoCAD 2022 and BricsCAD V25 and V27: a program may
  ;; give each answer with a call of its own; a text or a name may be that of a command
  (dolist (case '((:autocad-2022 "(0 0 0 0 (\"LINE\" \"LINE\" \"LINE\" \"CIRCLE\" \"TEXT\" \"LWPOLYLINE\") \"LINE\")") (:bricscad-v27 "(0 0 0 0 (\"LINE\" \"LINE\" \"LINE\" \"CIRCLE\" \"TEXT\" \"LWPOLYLINE\") \"LINE\")")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (setq e0 (entlast)) (defun one (l) (foreach x l (command x)) (logand 1 (getvar \"CMDACTIVE\"))) (defun ty (e / r) (while e (setq r (cons (cdr (assoc 0 (entget e))) r) e (entnext e))) (reverse r)) (list (one '(\"_.LINE\" (0.0 0.0) (1.0 0.0) (1.0 1.0) \"_C\")) (one '(\"_.CIRCLE\" (0.0 0.0) 2.0)) (one '(\"_.TEXT\" (0.0 0.0) 1.0 0.0 \"LINE\")) (one '(\"_.PLINE\" (0.0 0.0) \"_A\" (1.0 0.0) \"_L\" (2.0 0.0) \"\")) (ty (if e0 (entnext e0) (entnext))) (cdr (assoc 1 (entget (ssname (ssget \"_X\" '((0 . \"TEXT\"))) 0))))))"))))
  (dolist (case '((:autocad-2022 "(0 0 0 0 \"L9\" (0.0 2.0 0.0) \"\" \"L9\" 1 0)") (:bricscad-v27 "(0 0 0 0 \"L9\" (0.0 2.0 0.0) \"\" \"L9\" 1 0)")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (defun one (l) (foreach x l (command x)) (logand 1 (getvar \"CMDACTIVE\"))) (setq e (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) f (entmakex '((0 . \"LINE\") (10 0.0 1.0 0.0) (11 1.0 1.0 0.0)))) (list (one (list \"_.-GROUP\" \"_C\" \"G1\" \"\" e f \"\")) (one (list \"_.-LAYER\" \"_M\" \"L9\" \"_C\" \"1\" \"\" \"\")) (one (list \"_.CHPROP\" e \"\" \"_LA\" \"L9\" \"\")) (one (list \"_.ROTATE\" f \"\" '(0.0 1.0 0.0) \"_R\" 0.0 90.0)) (cdr (assoc 8 (entget e))) (mapcar '(lambda (x) (/ (fix (+ 0.5 (* 100 x))) 100.0)) (cdr (assoc 11 (entget f)))) (cdr (assoc 300 (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_GROUP\"))) \"G1\"))) (getvar \"CLAYER\") (one '(\"_.LINE\" (0.0 0.0))) (progn (command \"\") (getvar \"CMDACTIVE\"))))")))))

(test new-entities-take-other-properties-on-autocad
  ;; probes/sunset/probe-current-properties.lsp and -2: thickness of texts and rectangles
  (dolist (case '((:autocad-2022 "((39 . 4.0) (39 . 4.0) (39 . 0.0) (440 . 33554559))") (:bricscad-v27 "(NIL (39 . 4.0) (39 . 4.0) (440 . 33554559))")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (setvar \"THICKNESS\" 4.0) (setvar \"CETRANSPARENCY\" 50) (list (assoc 39 (entget (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\"))))) (assoc 39 (entget (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))))) (progn (command \"_.RECTANG\" '(0.0 0.0) '(1.0 1.0)) (assoc 39 (entget (entlast)))) (assoc 440 (entget (entlast)))))"))))
  ;; AutoCAD does not take the word for CETRANSPARENCY
  (dolist (case '((:autocad-2022 "(T 20)") (:bricscad-v27 "(NIL -1)")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (setvar \"CETRANSPARENCY\" 20) (list (vl-catch-all-error-p (vl-catch-all-apply 'setvar '(\"CETRANSPARENCY\" \"ByLayer\"))) (getvar \"CETRANSPARENCY\")))")))))

(test if-and-progn-are-applied-on-autocad
  ;; probes/sunset/probe-special-forms-as-functions.lsp
  (dolist (case '((:autocad-2022 "(2 3 3 (2 5) 7 NIL)") (:bricscad-v27 "ERR")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(list (apply 'if '(1 2 3)) (apply 'if '(nil 2 3)) (apply 'progn '(1 2 3)) (mapcar 'if '(1 nil) '(2 3) '(4 5)) (apply 'repeat '(2 5 7)) (apply 'repeat '(0 5)))")))))

(test the-small-commands-differ-on-autocad
  ;; probes/sunset/probe-everyday-commands.lsp, probe-dimension-commands.lsp
  ;; -RENAME asks again for a name that is taken
  (dolist (case '((:autocad-2022 "(0 \"S2\" 1 1)") (:bricscad-v27 "(0 \"S2\" 1 0)")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (command \"_.-STYLE\" \"S1\" \"simplex.shx\" 0.0 0.8 10.0 \"_N\" \"_N\" \"_N\") (command \"_.-STYLE\" \"S2\" \"simplex.shx\" 0.0 0.8 10.0 \"_N\" \"_N\" \"_N\") (command \"_.-RENAME\" \"_S\" \"S1\" \"S3\") (setq r (list (getvar \"CMDACTIVE\") (getvar \"TEXTSTYLE\") (if (tblsearch \"STYLE\" \"S3\") 1 0))) (command \"_.-RENAME\" \"_S\" \"S2\" \"S3\") (setq r (append r (list (logand 1 (getvar \"CMDACTIVE\"))))) (command) r)"))))
  ;; -ATTDEF: a version, and Lock position
  (dolist (case '((:autocad-2022 "(0 1)") (:bricscad-v27 "(1)")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (command \"_.-ATTDEF\" \"\" \"TAG\" \"p\" \"v\" '(0.0 0.0) 1.0 0.0) (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= 280 (car g))) (entget (entlast)))))"))))
  ;; -VIEW Window: 72; the UCS of the view
  (dolist (case '((:autocad-2022 "(0 NIL NIL NIL)") (:bricscad-v27 "(1 (0.0 0.0 0.0) (1.0 0.0 0.0) (0.0 1.0 0.0))")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (command \"_.-VIEW\" \"_W\" \"V1\" '(0.0 0.0) '(10.0 5.0)) (mapcar '(lambda (c) (cdr (assoc c (entget (tblobjname \"VIEW\" \"V1\"))))) '(72 110 111 112)))")))))

(test groups-differ-on-autocad
  ;; probes/sunset/probe-group-commands.lsp and -2: a new name in capitals, UNGROUP of a picked entity
  (dolist (case '((:autocad-2022 "(0 0 (\"NEW\") 0 NIL)") (:bricscad-v27 "(0 0 (\"new\") 1 (\"new\"))")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (setq e (entmakex (quote ((0 . \"POINT\") (10 0.0 0.0 0.0)))) f (entmakex (quote ((0 . \"POINT\") (10 1.0 0.0 0.0))))) (defun gn (/ d r) (foreach x (dictsearch (namedobjdict) \"ACAD_GROUP\") (if (= 3 (car x)) (setq r (cons (cdr x) r)))) (reverse r)) (defun c1 (l) (apply (quote command) l) (setq k (logand 1 (getvar \"CMDACTIVE\"))) (while (< 0 (getvar \"CMDACTIVE\")) (command)) k) (list (c1 (list \"_.-GROUP\" \"_C\" \"G1\" \"\" e f \"\")) (c1 (list \"_.-GROUP\" \"_REN\" \"G1\" \"new\")) (gn) (c1 (list \"_.UNGROUP\" e)) (gn)))"))))
  ;; no space in a name
  (dolist (case '((:autocad-2022 "(0 NIL)") (:bricscad-v27 "(0 (\"G 1\"))")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (setq e (entmakex (quote ((0 . \"POINT\") (10 0.0 0.0 0.0)))) f (entmakex (quote ((0 . \"POINT\") (10 1.0 0.0 0.0))))) (defun gn (/ d r) (foreach x (dictsearch (namedobjdict) \"ACAD_GROUP\") (if (= 3 (car x)) (setq r (cons (cdr x) r)))) (reverse r)) (defun c1 (l) (apply (quote command) l) (setq k (logand 1 (getvar \"CMDACTIVE\"))) (while (< 0 (getvar \"CMDACTIVE\")) (command)) k) (list (c1 (list \"_.-GROUP\" \"_C\" \"G 1\" \"\" e \"\")) (gn)))")))))

(test texts-and-ellipses-by-entmake-on-autocad
  ;; probes/sunset/probe-group-commands-3.lsp: (thickness, linetype scale) of ATTDEF, MTEXT, ELLIPSE
  (dolist (case '((:autocad-2022 "((4.0 2.0) (nil nil) (nil nil))") (:bricscad-v27 "((nil 2.0) (nil 2.0) (nil 2.0))")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (setvar \"THICKNESS\" 4.0) (setvar \"CELTSCALE\" 2.0) (mapcar '(lambda (d / e) (setq e (entget (entmakex d))) (list (cdr (assoc 39 e)) (cdr (assoc 48 e)))) '(((0 . \"ATTDEF\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"v\") (2 . \"T\") (3 . \"p\") (70 . 0)) ((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"v\")) ((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (40 . 0.5) (41 . 0.0) (42 . 6.0)))))")))))

(test dimension-commands-differ-on-autocad
  ;; probes/sunset/probe-dimension-commands*.lsp: a radius text without room is not one that was placed; the
  ;; lines of an angle; an ordinate as far over as beside; the text of the editor; on the edge of the box; a
  ;; series after an aligned dimension
  (dolist (case '((:autocad-2022 "((36) (164 (50.0 0.0 0.0)) ((10.0 0.0 0.0) (10.0 5.0 0.0)) (38 4.0) (\"mm\") (10.0) (3.14 10.0))") (:bricscad-v27 "((164) (164 (50.0 0.0 0.0)) ((10.0 5.0 0.0) (10.0 0.0 0.0)) (102 3.0) (\"\") (5.0) (0.0 10.0))")))
    (is (string-equal (second case)
                      (%activex-print (first case)
                                      "(progn (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (setvar \"DIMTXT\" 2.5) (setvar \"DIMASZ\" 2.5) (setvar \"DIMTIH\" 0) (setvar \"DIMTOH\" 0) (setvar \"DIMTAD\" 1) (setvar \"DIMGAP\" 0.625) (setq l1 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 5.0 0.0))) l2 (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) c1 (entmakex '((0 . \"CIRCLE\") (10 30.0 0.0 0.0) (40 . 5.0)))) (defun rn (x) (if (listp x) (mapcar 'rn x) (if (= (type x) 'REAL) (/ (fix (+ (* 100 x) (if (minusp x) -0.5 0.5))) 100.0) x))) (defun dm (l c / d) (apply 'command l) (setq d (entget (entlast))) (rn (mapcar '(lambda (k) (cdr (assoc k d))) c))) (list (dm (list \"_.DIMRADIUS\" (list c1 '(35.0 0.0 0.0)) '(35.5 1.0)) '(70)) (dm (list \"_.DIMRADIUS\" (list c1 '(35.0 0.0 0.0)) '(50.0 0.0)) '(70 11)) (dm (list \"_.DIMANGULAR\" (list l1 '(5.0 2.5 0.0)) (list l2 '(5.0 0.0 0.0)) '(8.0 2.0)) '(14 10)) (dm '(\"_.DIMORDINATE\" (3.0 4.0) (6.0 7.0)) '(70 42)) (dm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) \"_M\" \"mm\" (5.0 8.0)) '(1)) (dm '(\"_.DIMLINEAR\" (0.0 0.0) (10.0 5.0) (15.0 5.0)) '(42)) (progn (command \"_.DIMALIGNED\" '(0.0 0.0) '(10.0 0.0) '(5.0 4.0)) (dm '(\"_.DIMCONTINUE\" (20.0 0.0) \"\" \"\") '(50 42)))))")))))

(defparameter +layout-helpers+
  "(defun do (l) (apply 'command (cons \"_.-LAYOUT\" l)) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command))) (defun tabs (/ r) (vlax-for l (vla-get-layouts doc) (setq r (cons (list (vla-get-taborder l) (vla-get-name l) (vla-get-name (vla-get-block l))) r))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun in (e) (setq e (entget e)) (list (cdr (assoc 67 e)) (cdr (assoc 410 e)))) (defun ln (l) (in (entmakex (append '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)) l)))) (defun n410 (n / s) (if (setq s (ssget \"_X\" (list (cons 410 n)))) (sslength s) 0)) (defun err (f l / r) (setq r (vl-catch-all-apply f l)) (if (vl-catch-all-error-p r) 'error r)) "
  "AutoLISP: DO -LAYOUT, TABS the layouts by their tabs with their blocks, IN the space of an entity, LN a
line by ENTMAKE, N410 how many entities a layout has, ERR a call that may be an error.")

(test the-layouts-of-the-drawing
  ;; probes/sunset/probe-layouts.lsp and -2: AutoCAD 2022 and BricsCAD V27
  (dolist (case '(
                  ;; a new one and copies
                  ("(do '(\"_N\" \"LX\")) (do '(\"_N\" \"\")) (setq r (list (layoutlist) (tabs))) (do '(\"_C\" \"LX\" \"LY\")) (do '(\"_C\" \"lx\" \"\")) (do '(\"_C\" \"\" \"LD\")) (list r (tabs))"
                   "(((\"Layout1\" \"Layout2\" \"Layout3\" \"LX\") ((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space\") (2 \"Layout2\" \"*Paper_Space0\") (3 \"LX\" \"*Paper_Space2\") (4 \"Layout3\" \"*Paper_Space3\"))) ((0 \"Model\" \"*Model_Space\") (1 \"LD\" \"*Paper_Space6\") (2 \"Layout1\" \"*Paper_Space\") (3 \"Layout2\" \"*Paper_Space0\") (4 \"LX\" \"*Paper_Space2\") (5 \"LX (2)\" \"*Paper_Space5\") (6 \"LY\" \"*Paper_Space4\") (7 \"Layout3\" \"*Paper_Space3\")))"
                   "(((\"Layout1\" \"Layout2\" \"LX\" \"Layout3\") ((0 \"Model\" \"*Model_Space\") (1 \"Layout3\" \"*Paper_Space3\") (2 \"LX\" \"*Paper_Space2\") (3 \"Layout1\" \"*Paper_Space\") (4 \"Layout2\" \"*Paper_Space0\"))) ((0 \"Model\" \"*Model_Space\") (1 \"Layout3\" \"*Paper_Space3\") (2 \"LX\" \"*Paper_Space2\") (3 \"Layout1\" \"*Paper_Space\") (4 \"Layout2\" \"*Paper_Space0\") (5 \"LY\" \"*Paper_Space4\") (6 \"LX (2)\" \"*Paper_Space5\") (7 \"LD\" \"*Paper_Space6\")))")
                  ;; the current one is in *Paper_Space
                  ("(do '(\"_N\" \"LX\")) (do '(\"_S\" \"LX\")) (setq r (list (getvar \"CTAB\") (getvar \"TILEMODE\") (tabs) (ln nil))) (command \"_.CIRCLE\" '(0.0 0.0) 1.0) (setq r (cons (in (entlast)) r) b (vla-get-block (vla-item (vla-get-layouts doc) \"LX\"))) (list r (setvar \"CTAB\" \"layout1\") (getvar \"CTAB\") (vla-get-name b) (vla-get-count b) (n410 \"LX\") (vla-get-name (vla-get-layout (vla-get-paperspace doc))) (progn (setvar \"TILEMODE\" 1) (getvar \"CTAB\")) (progn (setvar \"TILEMODE\" 0) (getvar \"CTAB\")) (err 'setvar '(\"CTAB\" \"NOPE\")))"
                   "(((1 \"LX\") \"LX\" 0 ((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space2\") (2 \"Layout2\" \"*Paper_Space0\") (3 \"LX\" \"*Paper_Space\")) (1 \"LX\")) \"layout1\" \"Layout1\" \"*Paper_Space2\" 4 4 \"Layout1\" \"Model\" \"Layout1\" ERROR)"
                   "(((1 \"LX\") \"LX\" 0 ((0 \"Model\" \"*Model_Space\") (1 \"LX\" \"*Paper_Space\") (2 \"Layout1\" \"*Paper_Space2\") (3 \"Layout2\" \"*Paper_Space0\")) (1 \"LX\")) \"layout1\" \"Layout1\" \"*Paper_Space2\" 4 4 \"Layout1\" \"Model\" \"Layout1\" ERROR)")
                  ;; where ENTMAKE puts an entity
                  ("(do '(\"_N\" \"LX\")) (list (ln nil) (ln '((67 . 1))) (ln '((67 . 1) (410 . \"LX\"))) (ln '((410 . \"Model\"))) (ln '((67 . 1) (410 . \"NOPE\"))) (progn (setvar \"TILEMODE\" 0) (ln nil)) (ln '((410 . \"Model\"))) (n410 \"LX\") (n410 \"Layout1\") (sslength (ssget \"_X\" '((67 . 1)))))"
                   "((0 \"Model\") (1 \"Layout1\") (1 \"LX\") (0 \"Model\") (1 \"Layout1\") (1 \"Layout1\") (0 \"Model\") 1 5 6)"
                   "((0 \"Model\") (1 \"Layout1\") (1 \"LX\") (0 \"Model\") (1 \"Layout1\") (1 \"Layout1\") (0 \"Model\") 1 5 6)")
                  ;; copied with its contents, renamed and deleted
                  ("(do '(\"_N\" \"LX\")) (setvar \"CTAB\" \"LX\") (ln nil) (do '(\"_C\" \"LX\" \"LC\")) (do '(\"_R\" \"LX\" \"LZ\")) (setq r (list (n410 \"LC\") (n410 \"LX\") (n410 \"LZ\") (getvar \"CTAB\"))) (do '(\"_D\" \"\")) (setq r (list r (tabs) (getvar \"CTAB\") (n410 \"LZ\"))) (do '(\"_R\" \"LC\" \"lc\")) (list r (layoutlist) (progn (command \"_.UNDO\" 2) (layoutlist)))"
                   "(((3 0 3 \"LZ\") ((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space2\") (2 \"Layout2\" \"*Paper_Space0\") (3 \"LC\" \"*Paper_Space\")) \"LC\" 0) (\"Layout1\" \"Layout2\" \"lc\") (\"Layout1\" \"Layout2\" \"LC\" \"LZ\"))"
                   "(((3 0 3 \"LZ\") ((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space2\") (2 \"Layout2\" \"*Paper_Space0\") (3 \"LC\" \"*Paper_Space\")) \"LC\" 0) (\"Layout1\" \"Layout2\" \"LC\") (\"Layout1\" \"Layout2\" \"LZ\" \"LC\"))")
                  ;; what is refused
                  ("(do '(\"_N\" \"LX\")) (foreach l '((\"_N\" \"lx\") (\"_N\" \"A*B\") (\"_R\" \"LX\" \"Layout1\") (\"_C\" \"NOPE\" \"A\") (\"_R\" \"Model\" \"A\") (\"_D\" \"Model\") (\"_D\" \"L*\") (\"_S\" \"NOPE\")) (do l)) (list (layoutlist) (getvar \"CTAB\"))"
                   "((\"Layout1\" \"Layout2\" \"LX\") \"Model\")"
                   "((\"Layout1\" \"Layout2\" \"LX\") \"Model\")")
                  ;; the only one
                  ("(do '(\"_D\" \"Layout1\")) (ln '((67 . 1))) (do '(\"_D\" \"Layout2\")) (list (tabs) (n410 \"Layout1\") (n410 \"Layout2\"))"
                   "(((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space\")) 0 0)"
                   "(((0 \"Model\" \"*Model_Space\") (1 \"Layout2\" \"*Paper_Space\")) 0 1)")
                  ;; by ActiveX
                  ("(setq ls (vla-get-layouts doc) o (vla-add ls \"VA\")) (setq r (list (vla-get-name o) (vla-get-taborder o) (vla-get-name (vla-get-block o)) (if (= 'error (err 'vla-add (list ls \"VA\"))) 'error) (err 'vla-add (list ls \"A*B\")))) (vla-put-name o \"VB\") (vla-put-taborder o 1) (setq r (list r (tabs) (layoutlist) (err 'vla-put-name (list o \"Layout1\")) (err 'vla-put-taborder (list o 99)))) (vla-put-taborder o 1) (vla-put-activelayout doc o) (setq r (list r (getvar \"CTAB\") (vla-get-name (vla-get-activelayout doc)))) (vla-delete o) (list r (getvar \"CTAB\") (tabs) (err 'vla-delete (list (vla-item ls \"Model\"))))"
                   "((((\"VA\" 3 \"*Paper_Space2\" ERROR ERROR) ((0 \"Model\" \"*Model_Space\") (1 \"VB\" \"*Paper_Space2\") (2 \"Layout1\" \"*Paper_Space\") (3 \"Layout2\" \"*Paper_Space0\")) (\"Layout1\" \"Layout2\" \"VB\") ERROR ERROR) \"VB\" \"VB\") \"Layout1\" ((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space\") (2 \"Layout2\" \"*Paper_Space0\")) ERROR)"
                   "((((\"VA\" 3 \"*Paper_Space2\" NIL ERROR) ((0 \"Model\" \"*Model_Space\") (1 \"VB\" \"*Paper_Space2\") (1 \"Layout1\" \"*Paper_Space\") (2 \"Layout2\" \"*Paper_Space0\")) (\"Layout1\" \"Layout2\" \"VB\") ERROR NIL) \"VB\" \"VB\") \"Layout2\" ((0 \"Model\" \"*Model_Space\") (1 \"Layout1\" \"*Paper_Space2\") (2 \"Layout2\" \"*Paper_Space\")) ERROR)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +layout-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(defparameter +viewport-helpers+
  "(if (setq s (ssget \"_X\")) (repeat (setq i (sslength s)) (entdel (ssname s (setq i (1- i)))))) (setvar \"MEASUREMENT\" 1) (setvar \"LIMMIN\" '(0.0 0.0)) (setvar \"LIMMAX\" '(420.0 297.0)) (defun rnd (v) (cond ((= 'real (type v)) (/ (fix (+ (* 1000.0 v) (if (< v 0) -0.5 0.5))) 1000.0)) ((listp v) (if (atom (cdr v)) (if (cdr v) (cons (rnd (car v)) (rnd (cdr v))) (list (rnd (car v)))) (cons (rnd (car v)) (rnd (cdr v))))) (t v))) (defun vps (/ s i r) (if (setq s (ssget \"_X\" (list '(0 . \"VIEWPORT\") (cons 410 (getvar \"CTAB\"))))) (repeat (setq i (sslength s)) (setq r (cons (ssname s (setq i (1- i))) r)))) (vl-sort r '(lambda (a b) (< (gr 69 a) (gr 69 b))))) (defun gr (c e) (cdr (assoc c (entget e)))) (defun sh (e) (rnd (mapcar '(lambda (c) (gr c e)) '(69 68 10 41 12 45)))) (defun ids () (mapcar 'car (vports))) (defun ml () (entmakex '((0 . \"LINE\") (410 . \"Model\") (10 0.0 0.0 0.0) (11 20.0 10.0 0.0)))) (defun in (e) (list (cdr (assoc 410 (entget e))) (rnd (gr 10 e)))) (defun err (f a / r) (setq r (vl-catch-all-apply f a)) (if (vl-catch-all-error-p r) 'error r)) "
  "AutoLISP: an empty metric drawing; VPS the viewports of the layout, SH their groups 69 68 10 41 12 45, IDS those of
(vports), ML a line in the model, IN the layout and the point of an entity, ERR a call that may be an error.")

(test the-viewports-of-a-layout
  ;; probes/sunset/probe-layout-viewports.lsp and -2: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the two of a layout that is first current, and only then
                  ("(ml) (setq a (vps)) (setvar \"TILEMODE\" 0) (setq r (list a (mapcar 'sh (vps)) (rnd (list (getvar \"LIMMIN\") (getvar \"LIMMAX\") (getvar \"EXTMIN\") (getvar \"EXTMAX\") (getvar \"VIEWCTR\") (getvar \"VIEWSIZE\"))))) (setvar \"TILEMODE\" 1) (setvar \"TILEMODE\" 0) (list r (length (vps)) (ids) (getvar \"CVPORT\"))"
                   "((NIL ((1 1 (128.5 97.5 0.0) 222.18 (128.5 97.5 0.0) 222.18) (2 2 (128.5 97.5 0.0) 156.0 (10.0 5.0 0.0) 15.296)) ((-20.0 -7.5) (277.0 202.5) (25.7 19.5 0.0) (231.3 175.5 0.0) (128.5 97.5 0.0) 222.18)) 2 (1 2) 1)"
                   "((NIL ((1 1 (128.5 97.5 0.0) 222.18 (128.5 97.5 0.0) 222.18) (2 2 (128.5 97.5 0.0) 156.0 (10.0 5.0 0.0) 15.479)) ((-20.0 -7.5) (277.0 202.5) (25.7 19.5 0.0) (231.3 175.5 0.0) (128.5 97.5 0.0) 222.18)) 2 (1 2) 1)")
                  ;; the limits when the model is empty; those of the sheet are its own
                  ("(setvar \"CTAB\" \"Layout2\") (setq r (sh (cadr (vps)))) (setvar \"LIMMAX\" '(100.0 50.0)) (list r (getvar \"LIMMAX\") (progn (setvar \"TILEMODE\" 1) (getvar \"LIMMAX\")))"
                   "((2 2 (128.5 97.5 0.0) 156.0 (210.0 148.5 0.0) 321.226) (100.0 50.0) (420.0 297.0))"
                   "((2 2 (128.5 97.5 0.0) 156.0 (210.0 148.5 0.0) 325.051) (100.0 50.0) (420.0 297.0))")
                  ;; through a viewport to the model, and back to the sheet
                  ("(setvar \"TILEMODE\" 0) (defun now () (list (getvar \"CVPORT\") (ids) (vla-get-mspace doc) (in (entmakex '((0 . \"POINT\") (10 1.0 2.0 0.0)))))) (list (now) (progn (command \"_.MSPACE\") (now)) (progn (setvar \"TILEMODE\" 1) (setvar \"TILEMODE\" 0) (getvar \"CVPORT\")) (progn (command \"_.PSPACE\") (now)) (progn (vla-put-mspace doc :vlax-true) (getvar \"CVPORT\")) (progn (setvar \"CVPORT\" 1) (getvar \"CVPORT\")) (err 'setvar '(\"CVPORT\" 7)) (progn (err 'setvar '(\"CVPORT\" 2)) (getvar \"CVPORT\")))"
                   "((1 (1 2) :VLAX-FALSE (\"Layout1\" (1.0 2.0 0.0))) (2 (2 1) :VLAX-TRUE (\"Model\" (1.0 2.0 0.0))) 2 (1 (1 2) :VLAX-FALSE (\"Layout1\" (1.0 2.0 0.0))) 2 1 ERROR 1)"
                   "((1 (1 2) :VLAX-FALSE (\"Layout1\" (1.0 2.0 0.0))) (2 (2 1) :VLAX-TRUE (\"Model\" (1.0 2.0 0.0))) 2 (1 (1 2) :VLAX-FALSE (\"Layout1\" (1.0 2.0 0.0))) 2 1 ERROR 2)")
                  ;; MVIEW
                  ("(ml) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" '(1.0 1.0) '(4.0 3.0)) (setq e (entlast) r (list (cdr (sh e)) (ids))) (command \"_.MVIEW\" \"_OFF\" e \"\") (setq r (cons (list (gr 68 e) (gr 69 e) (ids)) r)) (command \"_.MVIEW\" \"_ON\" e \"\") (command \"_.MVIEW\" \"_L\" \"_ON\" e \"\") (setq r (cons (list (gr 69 e) (logand 16384 (gr 90 e))) r)) (command \"_.MVIEW\" \"2\" \"_V\" '(0.0 0.0) '(6.0 4.0)) (command \"_.MVIEW\" \"_F\") (list r (mapcar 'sh (cddr (vps))))"
                   "(((3 16384) (0 3 (1 2)) (2 (2.5 2.0 0.0) 2.0 (10.0 5.0 0.0) 15.296) (1 3 2)) ((3 5 (2.5 2.0 0.0) 2.0 (10.0 5.0 0.0) 15.296) (4 4 (1.5 2.0 0.0) 4.0 (10.0 5.0 0.0) 42.667) (5 3 (4.5 2.0 0.0) 4.0 (10.0 5.0 0.0) 42.667) (6 2 (128.5 97.5 0.0) 195.0 (10.0 5.0 0.0) 15.272)))"
                   "(((3 16384) (0 -1 (1 2)) (3 (2.5 2.0 0.0) 2.0 (10.0 5.0 0.0) 13.6) (1 2 3)) ((3 3 (2.5 2.0 0.0) 2.0 (10.0 5.0 0.0) 13.6) (4 4 (1.5 2.0 0.0) 4.0 (10.0 5.0 0.0) 27.2) (5 5 (4.5 2.0 0.0) 4.0 (10.0 5.0 0.0) 27.2) (6 6 (128.5 97.5 0.0) 195.0 (10.0 5.0 0.0) 15.479)))")
                  ;; by ActiveX: AddPViewport is off on AutoCAD; the scales
                  ("(setvar \"TILEMODE\" 0) (setq p (vla-get-paperspace doc) o (vla-addpviewport p (vlax-3d-point 5.0 5.0 0.0) 3.0 2.0) e (vlax-vla-object->ename o)) (setq r (list (sh e) (vla-get-viewporton o))) (vla-display o :vlax-true) (setq r (list r (gr 68 e)) o (vlax-ename->vla-object (cadr (vps)))) (vla-put-customscale o 0.5) (setq r (list r (gr 45 (cadr (vps))) (vla-get-standardscale o))) (vla-put-standardscale o 4) (vla-put-height o 78.0) (list r (vla-get-customscale o) (vla-get-displaylocked o) (vla-get-gridon o) (vla-get-objectname (vla-get-activepviewport doc)) (err 'vla-addpviewport (list (vla-get-modelspace doc) (vlax-3d-point 5.0 5.0 0.0) 3.0 2.0)))"
                   "(((((3 0 (5.0 5.0 0.0) 2.0 (128.5 97.5 0.0) 222.18) :VLAX-FALSE) 2) 312.0 3) 0.125 :VLAX-FALSE :VLAX-TRUE \"AcDbViewport\" ERROR)"
                   "(((((3 3 (5.0 5.0 0.0) 2.0 (0.0 0.0 0.0) 2.0) :VLAX-TRUE) 3) 312.0 3) 0.125 :VLAX-FALSE :VLAX-FALSE \"AcDbViewport\" ERROR)")
                  ;; no selection takes the sheet, and MOVE leaves what is shown
                  ("(ml) (setvar \"TILEMODE\" 0) (vla-put-customscale (vlax-ename->vla-object (cadr (vps))) 1.0) (command \"_.MOVE\" \"_ALL\" \"\" '(0.0 0.0) '(1.0 0.0)) (setq r (mapcar 'sh (vps))) (command \"_.ERASE\" \"_ALL\" \"\") (list r (length (vps)) (ids) (progn (command \"_.MSPACE\") (getvar \"CVPORT\")) (sslength (ssget \"_X\")))"
                   "(((1 1 (128.5 97.5 0.0) 222.18 (128.5 97.5 0.0) 222.18) (2 2 (129.5 97.5 0.0) 156.0 (10.0 5.0 0.0) 156.0)) 1 (1) 1 2)"
                   "(((1 1 (128.5 97.5 0.0) 222.18 (128.5 97.5 0.0) 222.18) (2 2 (129.5 97.5 0.0) 156.0 (10.0 5.0 0.0) 156.0)) 1 (1) 1 2)")
                  ;; CHSPACE: a new entity on BricsCAD, which stays in the model
                  ("(setvar \"TILEMODE\" 0) (vla-put-standardscale (vlax-ename->vla-object (cadr (vps))) 4) (setq c (entmakex '((0 . \"CIRCLE\") (10 128.5 97.5 0.0) (40 . 5.0)))) (command \"_.CHSPACE\" c \"\") (setq d (if (entget c) c (entlast)) r (list (eq c d) (in d) (gr 40 d) (getvar \"CVPORT\"))) (command \"_.CHSPACE\" d \"\") (setq d (if (entget d) d (entlast))) (list r (in d) (gr 40 d) (getvar \"CVPORT\"))"
                   "((T (\"Model\" (210.0 148.5 0.0)) 20.0 2) (\"Layout1\" (128.5 97.5 0.0)) 5.0 1)"
                   "((NIL (\"Model\" (210.0 148.5 0.0)) 20.0 2) (\"Layout1\" (128.5 97.5 0.0)) 5.0 2)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test zoom-and-pan-change-the-view
  ;; probes/sunset/probe-zoom.lsp and -2: AutoCAD 2022, BricsCAD V25 and V27; the window is 4:3 here
  (let ((helpers "(defun v () (rnd (list (getvar \"VIEWCTR\") (getvar \"VIEWSIZE\")))) (defun z (l) (apply 'command (cons \"_.ZOOM\" l)) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (v)) (defun zs (ls) (mapcar 'z ls)) (setq ln (ml) c (entmakex '((0 . \"CIRCLE\") (10 100.0 50.0 0.0) (40 . 10.0)))) "))
    (dolist (case '(
                    ;; windows, extents, scales
                    ("(zs '((\"_W\" (0.0 0.0) (40.0 20.0)) ((40.0 40.0) (0.0 0.0)) (\"_E\") (\"2x\") (\"_S\" \".5x\") (\"2\") (\"2xp\") (\"_A\") (\"_W\" (5.0 5.0) (5.0 5.0)) (\"0x\")))"
                     "(((20.0 10.0 0.0) 30.0) ((20.0 20.0 0.0) 40.0) ((55.0 30.0 0.0) 83.325) ((55.0 30.0 0.0) 41.663) ((55.0 30.0 0.0) 83.325) ((55.0 30.0 0.0) 148.5) ((55.0 30.0 0.0) 74.25) ((210.0 148.5 0.0) 318.15) ((210.0 148.5 0.0) 318.15) ((210.0 148.5 0.0) 318.15))"
                     "(((20.0 10.0 0.0) 30.0) ((20.0 20.0 0.0) 40.0) ((55.0 30.0 0.0) 84.15) ((55.0 30.0 0.0) 42.075) ((55.0 30.0 0.0) 84.15) ((55.0 30.0 0.0) 148.5) ((55.0 30.0 0.0) 74.25) ((210.0 148.5 0.0) 321.3) ((210.0 148.5 0.0) 321.3) ((210.0 148.5 0.0) 321.3))")
                    ;; centres, and back; -PAN; O is Out on BricsCAD
                    ("(setq r (zs (list '(\"_C\" (50.0 50.0) 100.0) '(\"_C\" (60.0 50.0) \"2x\") '(\"_C\" (70.0 50.0) \"\") '(\"_P\") '(\"_P\") (list \"_O\" c \"\")))) (command \"_.-PAN\" '(0.0 0.0) '(10.0 5.0)) (setq r (list r (v))) (command \"_.-PAN\" '(10.0 5.0) \"\") (list r (v))"
                     "(((((50.0 50.0 0.0) 100.0) ((60.0 50.0 0.0) 50.0) ((70.0 50.0 0.0) 50.0) ((60.0 50.0 0.0) 50.0) ((50.0 50.0 0.0) 100.0) ((100.0 50.0 0.0) 20.2)) ((90.0 45.0 0.0) 20.2)) ((80.0 40.0 0.0) 20.2))"
                     "(((((50.0 50.0 0.0) 100.0) ((60.0 50.0 0.0) 50.0) ((70.0 50.0 0.0) 50.0) ((60.0 50.0 0.0) 50.0) ((50.0 50.0 0.0) 100.0) ((50.0 50.0 0.0) 200.0)) ((40.0 45.0 0.0) 200.0)) ((40.0 45.0 0.0) 200.0))")
                    ;; a corner and a height; the names of the options
                    ("(mapcar '(lambda (l) (z '(\"_C\" (0.0 0.0) 100.0)) (z l)) (list '(\"_L\" (10.0 10.0) 50.0) '(\"_R\" (10.0 10.0) 50.0) '(\"_C\" (1.0 1.0) 0.0) '(\"_OU\") '(\"_In\") (list \"_OBJ\" c \"\")))"
                     "(((43.333 35.0 0.0) 50.0) ((0.0 0.0 0.0) 100.0) ((0.0 0.0 0.0) 100.0) ((0.0 0.0 0.0) 100.0) ((0.0 0.0 0.0) 100.0) ((100.0 50.0 0.0) 20.2))"
                     "(((43.333 35.0 0.0) 50.0) ((-23.333 -15.0 0.0) 50.0) ((0.0 0.0 0.0) 100.0) ((0.0 0.0 0.0) 200.0) ((0.0 0.0 0.0) 50.0) ((100.0 50.0 0.0) 20.4))")
                    ;; in a viewport: its scale, unless it is locked; the sheet has its own view
                    ("(z '(\"_C\" (5.0 5.0) 10.0)) (setvar \"TILEMODE\" 0) (setq vp (cadr (vps))) (command \"_.MSPACE\") (setq r (zs '((\"1/50xp\") (\"2xp\") (\"_W\" (0.0 0.0) (40.0 20.0)) (\"_C\" (20.0 25.0) \"1xp\") (\"_P\"))) r (list r (sh vp))) (vla-put-displaylocked (vlax-ename->vla-object vp) :vlax-true) (setq r (list r (z '(\"4xp\")))) (command \"_.PSPACE\") (setq r (list r (z '(\"1\")) (z '(\"_E\")) (sh vp))) (setvar \"TILEMODE\" 1) (list r (v))"
                     "(((((((55.0 30.0 0.0) 7800.0) ((55.0 30.0 0.0) 78.0) ((20.0 10.0 0.0) 30.35) ((20.0 25.0 0.0) 156.0) ((20.0 10.0 0.0) 30.35)) (2 1 (128.5 97.5 0.0) 156.0 (20.0 10.0 0.0) 30.35)) ((20.0 10.0 0.0) 30.35)) ((128.5 97.5 0.0) 210.0) ((128.5 97.5 0.0) 157.56) (2 2 (128.5 97.5 0.0) 156.0 (20.0 10.0 0.0) 30.35)) ((5.0 5.0 0.0) 10.0))"
                     "(((((((55.0 30.0 0.0) 7800.0) ((55.0 30.0 0.0) 78.0) ((20.0 10.0 0.0) 30.35) ((20.0 25.0 0.0) 156.0) ((20.0 10.0 0.0) 30.35)) (2 1 (128.5 97.5 0.0) 156.0 (20.0 10.0 0.0) 30.35)) ((20.0 10.0 0.0) 30.35)) ((128.5 97.5 0.0) 210.0) ((128.5 97.5 0.0) 159.12) (2 2 (128.5 97.5 0.0) 156.0 (20.0 10.0 0.0) 30.35)) ((5.0 5.0 0.0) 10.0))")))
      (destructuring-bind (source autocad bricscad) case
        (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
              for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ helpers source))
              do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got))))))

(defparameter +last-point-helpers+
  "(defun lp () (rnd (list (getvar \"LASTPOINT\") (getvar \"LASTANGLE\")))) (defun c (l) (setvar \"LASTPOINT\" '(1.0 2.0)) (apply 'command l) (lp)) (defun cs (ls) (mapcar 'c ls)) (setvar \"OSMODE\" 0) (defun g (e l / d) (setq d (entget e)) (rnd (mapcar '(lambda (c) (cdr (assoc c d))) l)))")

(test a-command-leaves-its-last-point
  ;; probes/sunset/probe-last-point.lsp and -2: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the last point, the first one, the centre; the angle of lines, arcs and polylines
                  ("(cs '((\"_.LINE\" (10.0 10.0) (30.0 20.0) (30.0 50.0) \"_C\") (\"_.CIRCLE\" (50.0 50.0) (55.0 50.0)) (\"_.CIRCLE\" \"_2P\" (50.0 50.0) (60.0 50.0)) (\"_.ARC\" (0.0 0.0) (5.0 5.0) (10.0 0.0)) (\"_.PLINE\" (0.0 0.0) (10.0 0.0) (10.0 10.0) \"_C\")))"
                   "(((30.0 50.0 0.0) -2.034) ((50.0 50.0 0.0) -2.034) ((60.0 50.0 0.0) -2.034) ((10.0 0.0 0.0) -1.571) ((10.0 10.0 0.0) -2.356))"
                   "(((10.0 10.0 0.0) 4.249) ((50.0 50.0 0.0) 4.249) ((60.0 50.0 0.0) 4.249) ((10.0 0.0 0.0) -1.571) ((10.0 10.0 0.0) 3.927))")
                  ("(cs '((\"_.ELLIPSE\" (0.0 0.0) (10.0 0.0) 3.0) (\"_.XLINE\" (0.0 0.0) (10.0 5.0) \"\") (\"_.XLINE\" \"_H\" (3.0 4.0) (5.0 6.0) \"\") (\"_.TEXT\" (5.0 6.0) 2.5 0.0 \"abc\") (\"_.ERASE\" \"_W\" (300.0 300.0) \"@10,10\" \"\") (\"_.-PAN\" (0.0 0.0) (1.0 1.0)) (\"_.ZOOM\" \"_C\" (50.0 50.0) 100.0) (\"_.ID\" (13.0 14.0))))"
                   "(((5.0 0.0 0.0) 0.0) ((0.0 0.0 0.0) 0.0) ((5.0 6.0 0.0) 0.0) ((5.0 6.0 0.0) 0.0) ((1.0 2.0 0.0) 0.0) ((1.0 2.0 0.0) 0.0) ((50.0 50.0 0.0) 0.0) ((13.0 14.0 0.0) 0.0))"
                   "(((5.0 0.0 0.0) 0.0) ((0.0 0.0 0.0) 0.0) ((5.0 6.0 0.0) 0.0) ((5.0 6.0 0.0) 0.0) ((310.0 310.0 0.0) 0.0) ((1.0 1.0 0.0) 0.0) ((1.0 2.0 0.0) 0.0) ((13.0 14.0 0.0) 0.0))")
                  ;; @ from it, and what goes on from a line or an arc
                  ("(defun p (l c) (setvar \"LASTPOINT\" '(1.0 2.0)) (apply 'command l) (g (entlast) c)) (setq r (list (p '(\"_.LINE\" \"@10,0\" \"@0,5\" \"\") '(10 11)) (p '(\"_.POINT\" \"@10<90\") '(10)) (p '(\"_.CIRCLE\" (50.0 50.0) \"@3,0\") '(10 40)) (p '(\"_.LINE\" \"\" (5.0 5.0) \"\") '(10 11)) (p '(\"_.ARC\" (10.0 0.0) \"_C\" (0.0 0.0) \"_A\" 90.0) '(50 51)) (p '(\"_.ARC\" \"\" (-10.0 20.0)) '(10 40)))) (setvar \"ANGBASE\" (/ pi 2)) (setq r (cons (p '(\"_.POINT\" \"@10<90\") '(10)) r)) (setvar \"ANGBASE\" 0.0) r"
                   "(((-9.0 2.0 0.0)) ((11.0 2.0 0.0) (11.0 7.0 0.0)) ((1.0 12.0 0.0)) ((50.0 50.0 0.0) 3.0) ((11.0 7.0 0.0) (5.0 5.0 0.0)) (0.0 1.571) ((0.0 20.0 0.0) 10.0))"
                   "(((-9.0 2.0 0.0)) ((11.0 2.0 0.0) (11.0 7.0 0.0)) ((1.0 12.0 0.0)) ((50.0 50.0 0.0) 3.0) ((11.0 7.0 0.0) (5.0 5.0 0.0)) (0.0 1.571) ((0.0 20.0 0.0) 10.0))")
                  ;; the UCS, the sheets, UNDO and ENTMAKE
                  ("(c '(\"_.UCS\" \"_O\" (100.0 0.0 0.0))) (command \"_.LINE\" '(10.0 10.0) '(30.0 20.0) \"\") (setq r (list (lp))) (command \"_.UCS\" \"_Z\" 90.0) (setq r (cons (lp) r)) (command \"_.POINT\" '(6.0 1.0)) (command \"_.UCS\" \"_W\") (setq r (cons (lp) r)) (command \"_.POINT\" '(5.0 5.0)) (command \"_.UNDO\" 1) (setq r (cons (lp) r)) (entmake '((0 . \"POINT\") (10 77.0 7.0 0.0))) (setq r (cons (lp) r)) (setvar \"TILEMODE\" 0) (setq r (cons (lp) r)) (setvar \"LASTPOINT\" '(8.0 9.0)) (setvar \"TILEMODE\" 1) (cons (lp) r)"
                   "(((5.0 5.0 0.0) 0.464) ((0.0 0.0 0.0) 0.0) ((5.0 5.0 0.0) 0.464) ((5.0 5.0 0.0) 0.464) ((99.0 6.0 0.0) 0.464) ((0.0 0.0 0.0) -1.107) ((30.0 20.0 0.0) 0.464))"
                   "(((8.0 9.0 0.0) 0.464) ((5.0 5.0 0.0) 0.464) ((5.0 5.0 0.0) 0.464) ((5.0 5.0 0.0) 0.464) ((99.0 6.0 0.0) 0.464) ((0.0 0.0 0.0) 0.464) ((30.0 20.0 0.0) 0.464))")
                  ;; LASTPOINT set while a command is open
                  ("(setvar \"LASTPOINT\" '(1.0 2.0)) (command \"_.LINE\") (command \"@1,0\") (setvar \"LASTPOINT\" '(9.0 9.0)) (command \"@1,0\") (setvar \"LASTPOINT\" '(9.0 9.0)) (command \"_POINT\" \"@1,1\") (list (g (entlast) '(10)) (g (ssname (ssget \"_X\" '((0 . \"LINE\") (10 2.0 2.0 0.0))) 0) '(10 11)))"
                   "(((10.0 10.0 0.0)) ((2.0 2.0 0.0) (3.0 2.0 0.0)))"
                   "(((10.0 10.0 0.0)) ((2.0 2.0 0.0) (3.0 2.0 0.0)))")
                  ;; one answer at a time
                  ("(setvar \"LASTPOINT\" '(1.0 2.0)) (command \"_.LINE\") (command \"@1,1\") (command \"@1,1\") (command \"@1,1\") (command \"\") (list (lp) (g (entlast) '(10 11)))"
                   "(((4.0 5.0 0.0) 0.785) ((3.0 4.0 0.0) (4.0 5.0 0.0)))"
                   "(((4.0 5.0 0.0) 0.785) ((3.0 4.0 0.0) (4.0 5.0 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test id-dist-and-area-set-their-variables
  ;; probes/sunset/probe-inquiry-commands.lsp
  (dolist (case '(
                  ("(defun v (l) (apply 'command l) (rnd (list (getvar \"AREA\") (getvar \"PERIMETER\") (getvar \"DISTANCE\") (getvar \"LASTPOINT\")))) (setvar \"LASTPOINT\" '(1.0 2.0)) (mapcar 'v '((\"_.DIST\" (1.0 1.0) \"@3,4\") (\"_.DIST\" (0.0 0.0) \"_M\" (3.0 0.0) (3.0 4.0) \"\") (\"_.AREA\" (0.0 0.0) (10.0 0.0) (10.0 10.0) \"\") (\"_.AREA\" (0.0 0.0 0.0) (10.0 0.0 5.0) (10.0 10.0 5.0) \"\") (\"_.AREA\" \"_A\" (0.0 0.0) (10.0 0.0) (10.0 10.0) \"\" (20.0 0.0) (30.0 0.0) (30.0 10.0) \"\" \"\")))"
                   "((0.0 0.0 5.0 (1.0 1.0 0.0)) (0.0 0.0 7.0 (3.0 4.0 0.0)) (50.0 34.142 7.0 (10.0 10.0 0.0)) (55.902 36.18 7.0 (10.0 10.0 5.0)) (100.0 34.142 7.0 (30.0 10.0 0.0)))"
                   "((0.0 0.0 5.0 (1.0 1.0 0.0)) (0.0 0.0 7.0 (3.0 4.0 0.0)) (50.0 34.142 7.0 (10.0 10.0 0.0)) (50.0 34.142 7.0 (10.0 10.0 5.0)) (100.0 34.142 7.0 (30.0 10.0 0.0)))")
                  ("(defun v (l) (apply 'command l) (rnd (list (getvar \"AREA\") (getvar \"PERIMETER\")))) (defun m (d) (entmakex d)) (setq b (m '((0 . \"CIRCLE\") (10 50.0 50.0 0.0) (40 . 10.0))) s (m '((0 . \"CIRCLE\") (10 50.0 50.0 0.0) (40 . 2.0))) p (m '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 10.0 0.0) (42 . 1.0) (10 10.0 5.0))) e (m '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0) (40 . 0.5) (41 . 0.0) (42 . 3.0))) l (m '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0))) q (progn (entmake '((0 . \"POLYLINE\") (66 . 1) (70 . 8) (10 0.0 0.0 0.0))) (foreach p '((0.0 0.0 0.0) (10.0 0.0 5.0) (10.0 5.0 5.0)) (entmake (list '(0 . \"VERTEX\") (cons 10 p) '(70 . 32)))) (entmake '((0 . \"SEQEND\"))) (entlast))) (list (v (list \"_.AREA\" \"_O\" b)) (v (list \"_.AREA\" \"_O\" p)) (v (list \"_.AREA\" \"_E\" e)) (v (list \"_.AREA\" \"_O\" l)) (v (list \"_.AREA\" \"_O\" q)) (v (list \"_.AREA\" \"_A\" \"_O\" b \"\" \"_S\" \"_O\" s \"\" \"\")))"
                   "((314.159 62.832) (34.817 17.854) (71.472 23.506) (71.472 23.506) (0.0 0.0) (301.593 12.566))"
                   "((314.159 62.832) (34.817 17.854) (71.472 23.506) (0.0 10.0) (27.951 16.18) (301.593 12.566))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test a-last-point-the-products-disagree-on-warns-when-it-is-used
  (flet ((warned-p (dialect source)
           (let ((printed (nth-value 1 (%rules-run dialect (concatenate 'string +last-point-helpers+ source)))))
             (and (search "[last-point]" printed) t))))
    (let ((closed "(command \"_.LINE\" '(0.0 0.0) '(5.0 0.0) '(5.0 5.0) \"_C\")"))
      (dolist (case `((,(concatenate 'string closed "(command \"_.POINT\" \"@1,1\")") t)
                      (,(concatenate 'string closed "(getvar \"LASTPOINT\")") t)
                      (,(concatenate 'string closed "(command \"_.POINT\" '(1.0 1.0))") nil)
                      (,(concatenate 'string closed "(setvar \"LASTPOINT\" '(1.0 1.0)) (command \"_.POINT\" \"@1,1\")") nil)
                      ("(command \"_.LINE\" '(0.0 0.0) \"@5,0\" \"@0,5\" \"\") (command \"_.POINT\" \"@1,1\")" nil)
                      ("(command \"_.ERASE\" \"_W\" '(300.0 300.0) '(301.0 301.0) \"\") (command \"_.POINT\" \"@1,1\")" t)))
        (destructuring-bind (source expected) case
          (dolist (dialect '(:autocad-2022 :bricscad-v27))
            (is (eq expected (warned-p dialect source)) "~A: ~A" dialect source)))))))

(defparameter +drawing-option-helpers+
  "(defun ga (e cs / r) (foreach x (entget e) (if (member (car x) cs) (setq r (cons (cdr x) r)))) (rnd (reverse r))) (defun ds (cs ls) (setvar \"PLINEWID\" 0.0) (mapcar '(lambda (l) (setvar \"LASTPOINT\" '(1.0 2.0)) (apply 'command l) (ga (entlast) cs)) ls))")

(test the-options-of-the-drawing-commands
  ;; probes/sunset/probe-drawing-options.lsp and -2: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; ARC: End with Center, Angle, Direction and Radius; Center with chord Length
                  ("(ds '(10 40 50 51) '((\"_.ARC\" (10.0 0.0) \"_C\" (0.0 0.0) \"_L\" 10.0) (\"_.ARC\" (10.0 0.0) \"_C\" (0.0 0.0) \"_L\" -10.0) (\"_.ARC\" (10.0 0.0) \"_E\" (0.0 20.0) (0.0 0.0)) (\"_.ARC\" (10.0 0.0) \"_E\" (0.0 10.0) \"_A\" -90.0) (\"_.ARC\" (10.0 0.0) \"_E\" (0.0 10.0) \"_D\" (10.0 5.0)) (\"_.ARC\" (10.0 0.0) \"_E\" (0.0 10.0) \"_R\" -10.0)))"
                   "(((0.0 0.0 0.0) 10.0 0.0 1.047) ((0.0 0.0 0.0) 10.0 0.0 5.236) ((0.0 0.0 0.0) 10.0 0.0 1.571) ((10.0 10.0 0.0) 10.0 3.142 4.712) ((0.0 0.0 0.0) 10.0 0.0 1.571) ((10.0 10.0 0.0) 10.0 4.712 3.142))"
                   "(((0.0 0.0 0.0) 10.0 0.0 1.047) ((0.0 0.0 0.0) 10.0 0.0 5.236) ((0.0 0.0 0.0) 10.0 0.0 1.571) ((10.0 10.0 0.0) 10.0 3.142 4.712) ((0.0 0.0 0.0) 10.0 0.0 1.571) ((10.0 10.0 0.0) 10.0 4.712 3.142))")
                  ;; PLINE: arcs, by each of their options
                  ("(ds '(10 42) '((\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" (10.0 10.0) \"_L\" (0.0 10.0) \"\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" (10.0 10.0) \"_CL\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" \"_A\" 90.0 \"_CE\" (10.0 5.0) \"_L\" (0.0 5.0) \"\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" \"_CE\" (10.0 5.0) \"_L\" 5.0 \"_L\" (0.0 5.0) \"\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" \"_D\" (10.0 5.0) (20.0 0.0) \"_L\" (0.0 5.0) \"\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" \"_R\" 10.0 \"_A\" 90.0 45.0 \"_L\" (0.0 5.0) \"\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"_A\" \"_S\" (15.0 5.0) (10.0 10.0) \"_L\" (0.0 5.0) \"\")))"
                   "(((0.0 0.0) 0.0 (10.0 0.0) 1.0 (10.0 10.0) 0.0 (0.0 10.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 1.0 (10.0 10.0) 0.414) ((0.0 0.0) 0.0 (10.0 0.0) 0.414 (15.0 5.0) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 0.268 (14.33 2.5) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) -1.0 (20.0 0.0) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 0.414 (20.0 10.0) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 1.0 (10.0 10.0) 0.0 (0.0 5.0) 0.0))"
                   "(((0.0 0.0) 0.0 (10.0 0.0) 1.0 (10.0 10.0) 0.0 (0.0 10.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 1.0 (10.0 10.0) 0.414) ((0.0 0.0) 0.0 (10.0 0.0) 0.414 (15.0 5.0) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 0.268 (14.33 2.5) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) -1.0 (20.0 0.0) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 0.414 (20.0 10.0) 0.0 (0.0 5.0) 0.0) ((0.0 0.0) 0.0 (10.0 0.0) 1.0 (10.0 10.0) 0.0 (0.0 5.0) 0.0))")
                  ;; PLINE: widths, which stay, and Length
                  ("(ds '(10 40 41) '((\"_.PLINE\" (0.0 0.0) (3.0 4.0) \"_L\" 5.0 \"\") (\"_.PLINE\" (0.0 0.0) \"_W\" 1.0 2.0 (10.0 0.0) (20.0 0.0) \"\") (\"_.PLINE\" (0.0 0.0) (10.0 0.0) \"\") (\"_.PLINE\" (0.0 0.0) \"_H\" 1.0 2.0 (10.0 0.0) \"_W\" 0.0 0.0 \"\")))"
                   "(((0.0 0.0) 0.0 0.0 (3.0 4.0) 0.0 0.0 (6.0 8.0) 0.0 0.0) ((0.0 0.0) 1.0 2.0 (10.0 0.0) 2.0 2.0 (20.0 0.0) 2.0 2.0) ((0.0 0.0) 2.0 2.0 (10.0 0.0) 2.0 2.0) ((0.0 0.0) 2.0 4.0 (10.0 0.0) 0.0 0.0))"
                   "(((0.0 0.0) 0.0 0.0 (3.0 4.0) 0.0 0.0 (6.0 8.0) 0.0 0.0) ((0.0 0.0) 1.0 2.0 (10.0 0.0) 2.0 2.0 (20.0 0.0) 2.0 2.0) ((0.0 0.0) 2.0 2.0 (10.0 0.0) 2.0 2.0) ((0.0 0.0) 2.0 4.0 (10.0 0.0) 0.0 0.0))")
                  ;; RECTANG: its options, which stay too
                  ("(ds '(43 38 39 10 42) '((\"_.RECTANG\" \"_W\" 0.5 (0.0 0.0) (10.0 5.0)) (\"_.RECTANG\" \"_W\" 0.0 \"_F\" 1.0 (0.0 0.0) (10.0 5.0)) (\"_.RECTANG\" (10.0 5.0) (0.0 0.0)) (\"_.RECTANG\" \"_F\" 3.0 (0.0 0.0) (10.0 5.0)) (\"_.RECTANG\" \"_F\" 0.0 \"_C\" 1.0 2.0 (0.0 0.0) (10.0 5.0)) (\"_.RECTANG\" \"_C\" 0.0 0.0 \"_E\" 3.0 \"_T\" 2.0 (0.0 0.0) (10.0 5.0)) (\"_.RECTANG\" \"_E\" 0.0 \"_T\" 0.0 (0.0 0.0) \"_R\" 30.0 (10.0 10.0)) (\"_.RECTANG\" (0.0 0.0) \"_R\" 0.0 (10.0 10.0))))"
                   "((0.5 0.0 0.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 5.0) 0.0 (0.0 5.0) 0.0) (0.0 0.0 0.0 (0.0 1.0) 0.414 (1.0 0.0) 0.0 (9.0 0.0) 0.414 (10.0 1.0) 0.0 (10.0 4.0) 0.414 (9.0 5.0) 0.0 (1.0 5.0) 0.414 (0.0 4.0) 0.0) (0.0 0.0 0.0 (10.0 4.0) 0.414 (9.0 5.0) 0.0 (1.0 5.0) 0.414 (0.0 4.0) 0.0 (0.0 1.0) 0.414 (1.0 0.0) 0.0 (9.0 0.0) 0.414 (10.0 1.0) 0.0) (0.0 0.0 0.0 (0.0 0.0) 0.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 5.0) 0.0 (10.0 5.0) 0.0 (0.0 5.0) 0.0 (0.0 5.0) 0.0) (0.0 0.0 0.0 (0.0 1.0) 0.0 (2.0 0.0) 0.0 (9.0 0.0) 0.0 (10.0 2.0) 0.0 (10.0 4.0) 0.0 (8.0 5.0) 0.0 (1.0 5.0) 0.0 (0.0 3.0) 0.0) (0.0 3.0 2.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 5.0) 0.0 (0.0 5.0) 0.0) (0.0 0.0 0.0 (0.0 0.0) 0.0 (11.83 6.83) 0.0 (10.0 10.0) 0.0 (-1.83 3.17) 0.0) (0.0 0.0 0.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 10.0) 0.0 (0.0 10.0) 0.0))"
                   "((0.5 0.0 0.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 5.0) 0.0 (0.0 5.0) 0.0) (0.0 0.0 0.0 (1.0 0.0) 0.0 (9.0 0.0) 0.414 (10.0 1.0) 0.0 (10.0 4.0) 0.414 (9.0 5.0) 0.0 (1.0 5.0) 0.414 (0.0 4.0) 0.0 (0.0 1.0) 0.414) (0.0 0.0 0.0 (9.0 5.0) 0.0 (1.0 5.0) 0.414 (0.0 4.0) 0.0 (0.0 1.0) 0.414 (1.0 0.0) 0.0 (9.0 0.0) 0.414 (10.0 1.0) 0.0 (10.0 4.0) 0.414) (0.0 0.0 0.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 5.0) 0.0 (0.0 5.0) 0.0) (0.0 0.0 0.0 (2.0 0.0) 0.0 (9.0 0.0) 0.0 (10.0 2.0) 0.0 (10.0 4.0) 0.0 (8.0 5.0) 0.0 (1.0 5.0) 0.0 (0.0 3.0) 0.0 (0.0 1.0) 0.0) (0.0 3.0 2.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 5.0) 0.0 (0.0 5.0) 0.0) (0.0 0.0 0.0 (0.0 0.0) 0.0 (11.83 6.83) 0.0 (10.0 10.0) 0.0 (-1.83 3.17) 0.0) (0.0 0.0 0.0 (0.0 0.0) 0.0 (10.0 0.0) 0.0 (10.0 10.0) 0.0 (0.0 10.0) 0.0))")
                  ;; ELLIPSE: arcs, Rotation, a point for the other axis
                  ("(ds '(10 11 40 41 42) '((\"_.ELLIPSE\" (0.0 0.0) (10.0 0.0) (5.0 4.0)) (\"_.ELLIPSE\" (0.0 0.0) (10.0 0.0) \"_R\" 60.0) (\"_.ELLIPSE\" \"_A\" \"_C\" (0.0 0.0) (10.0 0.0) 3.0 30.0 90.0) (\"_.ELLIPSE\" \"_A\" (0.0 0.0) (10.0 0.0) 3.0 30.0 \"_I\" 90.0) (\"_.ELLIPSE\" \"_A\" (0.0 0.0) (10.0 0.0) 3.0 \"_P\" 30.0 90.0)))"
                   "(((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.8 0.0 6.283) ((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.5 0.0 6.283) ((0.0 0.0 0.0) (10.0 0.0 0.0) 0.3 1.092 1.571) ((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.6 0.766 1.904) ((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.6 0.524 1.571))"
                   "(((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.8 0.0 6.283) ((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.5 0.0 6.283) ((0.0 0.0 0.0) (10.0 0.0 0.0) 0.3 1.092 1.571) ((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.6 0.766 1.904) ((5.0 0.0 0.0) (-5.0 0.0 0.0) 0.6 0.524 1.571))")
                  ;; POLYGON by a point, TEXT between two points, INSERT by a corner and with the options first
                  ("(entmake '((0 . \"BLOCK\") (2 . \"DRB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (append (ds '(10) '((\"_.POLYGON\" 4 (20.0 20.0) \"_I\" (25.0 20.0)) (\"_.POLYGON\" 5 (20.0 20.0) \"_C\" (24.0 23.0)))) (ds '(40 41 50 72) '((\"_.TEXT\" \"_J\" \"_A\" (5.0 6.0) (25.0 6.0) \"ABC\") (\"_.TEXT\" \"_J\" \"_F\" (5.0 6.0) (25.0 16.0) 2.5 \"fjf\"))) (ds '(10 41 42 43 50) '((\"_.-INSERT\" \"DRB\" (7.0 8.0) \"_C\" (9.0 11.0) 0.0) (\"_.-INSERT\" \"DRB\" \"_R\" 30.0 (7.0 8.0) 1.0 1.0) (\"_.-INSERT\" \"DRB\" (7.0 8.0) \"_XYZ\" 1.0 2.0 3.0 0.0))))"
                   "(((25.0 20.0) (20.0 25.0) (15.0 20.0) (20.0 15.0)) ((21.82 25.906) (14.945 23.556) (15.056 16.292) (21.999 14.152) (26.18 20.094)) (6.963 0.0 1.0 3) (2.5 0.464 7.88 5) ((7.0 8.0 0.0) 2.0 3.0 2.0 0.0) ((7.0 8.0 0.0) 1.0 1.0 1.0 0.524) ((7.0 8.0 0.0) 1.0 2.0 3.0 0.0))"
                   "(((25.0 20.0) (20.0 25.0) (15.0 20.0) (20.0 15.0)) ((21.82 25.906) (14.945 23.556) (15.056 16.292) (21.999 14.152) (26.18 20.094)) (6.963 0.0 1.0 3) (2.5 0.464 8.231 5) ((7.0 8.0 0.0) 2.0 3.0 2.0 0.0) ((7.0 8.0 0.0) 1.0 1.0 1.0 0.524) ((7.0 8.0 0.0) 1.0 2.0 3.0 0.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+
                                                           +drawing-option-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test an-option-the-products-read-differently-warns
  (flet ((warned-p (dialect source)
           (and (search "[drawing-option]" (nth-value 1 (%rules-run dialect source))) t)))
    (dolist (case '(("(command \"_.ARC\" '(10.0 0.0) \"_E\" '(0.0 20.0) \"_C\" '(0.0 0.0))" t)
                    ("(command \"_.ARC\" '(10.0 0.0) \"_E\" '(0.0 20.0) '(0.0 0.0))" nil)
                    ("(command \"_.RECTANG\" \"_F\" 1.0 '(0.0 0.0) '(10.0 5.0))" t)
                    ("(command \"_.RECTANG\" '(0.0 0.0) \"_D\" 8.0 4.0 '(10.0 5.0))" t)
                    ("(command \"_.RECTANG\" '(0.0 0.0) '(10.0 5.0))" nil)))
      (destructuring-bind (source expected) case
        (dolist (dialect '(:autocad-2022 :bricscad-v27))
          (is (eq expected (warned-p dialect source)) "~A: ~A" dialect source))))))

(defparameter +edit-option-helpers+
  "(defun tk (x) (cond ((and x (= 'SYM (type x))) (eval x)) ((and (listp x) (= 'SYM (type (car x)))) (list (eval (car x)) (list (cadr x) (caddr x) 0.0))) (t x))) (defun ln (x y u v) (entmakex (list '(0 . \"LINE\") (list 10 x y 0.0) (list 11 u v 0.0)))) (defun ci (x y r) (entmakex (list '(0 . \"CIRCLE\") (list 10 x y 0.0) (cons 40 r)))) (defun ar (r u v) (entmakex (list '(0 . \"ARC\") '(10 0.0 0.0 0.0) (cons 40 r) (cons 50 u) (cons 51 v)))) (defun pl (c ps) (entmakex (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length ps)) (cons 70 c)) (mapcar '(lambda (p) (cons 10 p)) ps)))) (defun es (ls) (mapcar '(lambda (l / e r) (setq a nil b nil c nil) (mapcar 'set '(a b c) (mapcar 'eval (car l))) (setvar \"LASTPOINT\" '(1.0 2.0)) (apply 'command (mapcar 'tk (cdr l))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (setq e (entnext)) (while e (setq r (cons (cons (cdr (assoc 0 (entget e))) (ga e '(10 11 40 42 50 51 210))) r)) (entdel e) (setq e (entnext e))) (append (reverse r) (list (rnd (getvar \"LASTPOINT\"))))) ls))")

(test the-options-of-the-editing-commands
  ;; probes/sunset/probe-edit-options.lsp to -5: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; OFFSET: Through, Erase, Multiple and Undo; a circle; a polyline
                  ("(es '((((ln 0.0 0.0 10.0 0.0)) \"_.OFFSET\" \"_T\" (a 5.0 0.0) (3.0 4.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.OFFSET\" \"_E\" \"_Y\" 2.0 (a 5.0 0.0) (5.0 5.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.OFFSET\" \"_E\" \"_N\" 2.0 (a 5.0 0.0) \"_M\" (5.0 5.0) (5.0 5.0) \"_U\" \"\" \"\") (((ci 0.0 0.0 5.0)) \"_.OFFSET\" 2.0 (a 5.0 0.0) (9.0 0.0) \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.OFFSET\" 1.0 (a 5.0 0.0) (5.0 -5.0) \"\")))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (10.0 4.0 0.0) (0.0 0.0 1.0)) (3.0 4.0 0.0)) ((\"LINE\" (0.0 2.0 0.0) (10.0 2.0 0.0) (0.0 0.0 1.0)) (5.0 5.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (10.0 2.0 0.0) (0.0 0.0 1.0)) (5.0 5.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"CIRCLE\" (0.0 0.0 0.0) 7.0 (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (0.0 -1.0) 0.0 0.0 (11.0 -1.0) 0.0 0.0 (11.0 7.0) 0.0 0.0 (0.0 7.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 -5.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (10.0 4.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LINE\" (0.0 2.0 0.0) (10.0 2.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (10.0 2.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"CIRCLE\" (0.0 0.0 0.0) 7.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (0.0 -1.0) 0.0 0.0 (11.0 -1.0) 0.0 0.0 (11.0 7.0) 0.0 0.0 (0.0 7.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 -5.0 0.0)))")
                  ;; COPY: several, an array, one that fits, a displacement; without Multiple there is one copy
                  ("(es '((((ln 0.0 0.0 10.0 0.0)) \"_.COPY\" a \"\" \"_M\" (0.0 0.0) (3.0 4.0) (6.0 8.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.COPY\" a \"\" (0.0 0.0) \"_A\" 3 (0.0 2.0)) (((ln 0.0 0.0 10.0 0.0)) \"_.COPY\" a \"\" (0.0 0.0) \"_A\" 4 \"_F\" (0.0 9.0)) (((ln 0.0 0.0 10.0 0.0)) \"_.COPY\" a \"\" \"_D\" (3.0 4.0)) (((ln 0.0 0.0 10.0 0.0)) \"_.COPY\" a \"\" \"_M\" (0.0 0.0) (3.0 4.0) (6.0 8.0) \"_U\" \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.COPY\" a \"\" (0.0 0.0) (3.0 4.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (6.0 8.0 0.0) (16.0 8.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (10.0 2.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (10.0 4.0 0.0) (0.0 0.0 1.0)) (0.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 3.0 0.0) (10.0 3.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 6.0 0.0) (10.0 6.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 9.0 0.0) (10.0 9.0 0.0) (0.0 0.0 1.0)) (0.0 9.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (3.0 4.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (3.0 4.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (6.0 8.0 0.0) (16.0 8.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (10.0 2.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (10.0 4.0 0.0) (0.0 0.0 1.0)) (0.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 3.0 0.0) (10.0 3.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 6.0 0.0) (10.0 6.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 9.0 0.0) (10.0 9.0 0.0) (0.0 0.0 1.0)) (0.0 9.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (3.0 4.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 4.0 0.0) (13.0 4.0 0.0) (0.0 0.0 1.0)) (3.0 4.0 0.0)))")
                  ;; SCALE and ROTATE: Copy, Reference, RETURN for the last angle
                  ("(es '((((ln 0.0 0.0 10.0 0.0)) \"_.SCALE\" a \"\" (0.0 0.0) \"_C\" 2.0) (((ln 0.0 0.0 10.0 0.0)) \"_.SCALE\" a \"\" (0.0 0.0) \"_R\" 5.0 10.0) (((ln 0.0 0.0 10.0 0.0)) \"_.SCALE\" a \"\" (0.0 0.0) \"_R\" (0.0 0.0) (4.0 0.0) 10.0) (((ln 0.0 0.0 10.0 0.0)) \"_.ROTATE\" a \"\" (0.0 0.0) \"_C\" 30.0) (((ln 0.0 0.0 10.0 0.0)) \"_.ROTATE\" a \"\" (0.0 0.0) \"_R\" 10.0 40.0) (((ln 0.0 0.0 10.0 0.0)) \"_.ROTATE\" a \"\" (0.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.ROTATE\" a \"\" (1.0 1.0) (1.0 5.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (25.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (2.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 1.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (20.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (25.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (2.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 1.0 0.0)))")
                  ;; ALIGN by one pair and by two, to scale
                  ("(es '((((ln 0.0 0.0 10.0 0.0)) \"_.ALIGN\" a \"\" (0.0 0.0) (5.0 5.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.ALIGN\" a \"\" (0.0 0.0) (5.0 5.0) (10.0 0.0) (5.0 25.0) \"\" \"_N\") (((ln 0.0 0.0 10.0 0.0)) \"_.ALIGN\" a \"\" (0.0 0.0) (5.0 5.0) (10.0 0.0) (5.0 25.0) \"\" \"_Y\")))"
                   "(((\"LINE\" (5.0 5.0 0.0) (15.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (5.0 5.0 0.0) (5.0 15.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (5.0 5.0 0.0) (5.0 25.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (5.0 5.0 0.0) (15.0 5.0 0.0) (0.0 0.0 1.0)) (5.0 5.0 0.0)) ((\"LINE\" (5.0 5.0 0.0) (5.0 15.0 0.0) (0.0 0.0 1.0)) (5.0 25.0 0.0)) ((\"LINE\" (5.0 5.0 0.0) (5.0 25.0 0.0) (0.0 0.0 1.0)) (5.0 25.0 0.0)))")
                  ;; LENGTHEN: lines, arcs, and polylines, which may lose segments
                  ("(es '((((ln 0.0 0.0 10.0 0.0)) \"_.LENGTHEN\" \"_DE\" 3.0 (a 1.0 0.0) (a 9.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.LENGTHEN\" \"_P\" 150.0 (a 9.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.LENGTHEN\" \"_T\" 4.0 (a 9.0 0.0) \"_U\" \"\") (((ar 5.0 0.0 1.0)) \"_.LENGTHEN\" \"_DE\" 2.5 (a 2.7 4.2) \"\") (((ar 5.0 0.0 1.0)) \"_.LENGTHEN\" \"_T\" \"_A\" 90.0 (a 2.7 4.2) \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.LENGTHEN\" \"_DE\" 3.0 (a 1.0 6.0) \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.LENGTHEN\" \"_DE\" -12.0 (a 1.0 6.0) \"\") (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 10.0 0.0) (42 . 0.41421356) (10 15.0 5.0)))) \"_.LENGTHEN\" \"_DE\" 3.0 (a 15.0 5.0) \"\")))"
                   "(((\"LINE\" (-3.0 0.0 0.0) (13.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (15.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 1.5) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 1.571) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (-3.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 4.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.603 (14.127 7.823) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (-3.0 0.0 0.0) (13.0 0.0 0.0) (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (15.0 0.0 0.0) (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 1.5) (2.7 4.2 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 1.571) (2.7 4.2 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (-3.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 6.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 4.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 6.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.603 (14.127 7.823) 0.0 0.0 (0.0 0.0 1.0)) (15.0 5.0 0.0)))")
                  ;; JOIN: lines, arcs, an arc into a circle; a line and what meets it only on BricsCAD; BREAK of an arc
                  ("(es '((((ln 0.0 0.0 4.0 0.0) (ln 6.0 0.0 10.0 0.0)) \"_.JOIN\" a b \"\") (((ln 0.0 0.0 4.0 0.0) (ln 4.0 0.0 4.0 5.0)) \"_.JOIN\" a b \"\") (((ar 5.0 0.0 1.0) (ar 5.0 2.0 3.0)) \"_.JOIN\" a b \"\") (((pl 0 '((0.0 0.0) (10.0 0.0))) (ln 10.0 0.0 10.0 5.0)) \"_.JOIN\" a b \"\") (((ar 5.0 0.0 1.0)) \"_.JOIN\" a \"_L\") (((ar 5.0 0.0 3.0)) \"_.BREAK\" (a 2.7 4.2) (-2.7 4.2))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (4.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (4.0 0.0 0.0) (4.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 3.0) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 5.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 0.999) (\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 2.142 3.0) (-2.7 4.2 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (4.0 0.0) 0.0 0.0 (4.0 5.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 3.0) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 5.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 1.0) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 0.999) (\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 2.142 3.0) (-2.7 4.2 0.0)))")
                  ;; -ARRAY: a cell, and the polar one by the angle between; DIVIDE and MEASURE
                  ("(es '((((ln 0.0 0.0 10.0 0.0)) \"_.-ARRAY\" a \"\" \"_R\" 2 2 (0.0 0.0) (20.0 5.0)) (((ln 0.0 0.0 10.0 0.0)) \"_.-ARRAY\" a \"\" \"_P\" (0.0 0.0) \"\" 90.0 30.0 \"_Y\") (((ln 0.0 0.0 10.0 0.0)) \"_.-ARRAY\" a \"\" \"_P\" (0.0 5.0) 3 180.0 \"_N\") (((ln 0.0 0.0 10.0 0.0)) \"_.DIVIDE\" (a 5.0 0.0) 4) (((ci 0.0 0.0 5.0)) \"_.DIVIDE\" (a 5.0 0.0) 4) (((ln 0.0 0.0 10.0 0.0)) \"_.MEASURE\" (a 9.0 0.0) 4.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 5.0 0.0) (10.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (20.0 0.0 0.0) (30.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (20.0 5.0 0.0) (30.0 5.0 0.0) (0.0 0.0 1.0)) (20.0 5.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (5.0 8.66 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 5.0 0.0) (15.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 10.0 0.0) (10.0 10.0 0.0) (0.0 0.0 1.0)) (0.0 5.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"POINT\" (2.5 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (5.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (7.5 0.0 0.0) (0.0 0.0 1.0) 0.0) (1.0 2.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"POINT\" (5.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (0.0 5.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (-5.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (0.0 -5.0 0.0) (0.0 0.0 1.0) 0.0) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"POINT\" (2.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (6.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (20.0 0.0 0.0) (30.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 5.0 0.0) (10.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (20.0 5.0 0.0) (30.0 5.0 0.0) (0.0 0.0 1.0)) (20.0 5.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (8.66 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (5.0 8.66 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 5.0 0.0) (15.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 10.0 0.0) (10.0 10.0 0.0) (0.0 0.0 1.0)) (0.0 5.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"POINT\" (2.5 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (5.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (7.5 0.0 0.0) (0.0 0.0 1.0) 0.0) (5.0 0.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"POINT\" (0.0 5.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (-5.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (0.0 -5.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (5.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (5.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"POINT\" (6.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (\"POINT\" (2.0 0.0 0.0) (0.0 0.0 1.0) 0.0) (9.0 0.0 0.0)))")
                  ;; XLINE: Ang, from a line too, Bisect and Offset
                  ("(es '((() \"_.XLINE\" \"_A\" 30.0 (1.0 1.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.XLINE\" \"_A\" \"_R\" (a 5.0 0.0) 45.0 (1.0 1.0) \"\") (() \"_.XLINE\" \"_B\" (0.0 0.0) (5.0 0.0) (0.0 5.0) \"\") (((ln 0.0 0.0 10.0 0.0)) \"_.XLINE\" \"_O\" 2.0 (a 5.0 0.0) (5.0 5.0) \"\")))"
                   "(((\"XLINE\" (1.0 1.0 0.0) (0.866 0.5 0.0)) (1.0 1.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"XLINE\" (1.0 1.0 0.0) (0.707 0.707 0.0)) (1.0 1.0 0.0)) ((\"XLINE\" (0.0 0.0 0.0) (0.707 0.707 0.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"XLINE\" (0.0 2.0 0.0) (1.0 0.0 0.0)) (5.0 5.0 0.0)))"
                   "(((\"XLINE\" (1.0 1.0 0.0) (0.866 0.5 0.0)) (1.0 1.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"XLINE\" (1.0 1.0 0.0) (0.707 0.707 0.0)) (1.0 1.0 0.0)) ((\"XLINE\" (0.0 0.0 0.0) (0.707 0.707 0.0)) (0.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"XLINE\" (0.0 2.0 0.0) (1.0 0.0 0.0)) (5.0 5.0 0.0)))")
                  ;; FILLET: Radius ends it; crossing, parallel, not trimmed; an arc and a circle
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_R\" 2.0) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" (a 8.0 0.0) (b 0.0 8.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_T\" \"_N\" (a 8.0 0.0) (b 0.0 8.0)) (((ln 0.0 0.0 10.0 0.0) (ln 5.0 -5.0 5.0 5.0)) \"_.FILLET\" \"_T\" \"_T\" (a 1.0 0.0) (b 5.0 4.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 4.0 8.0 4.0)) \"_.FILLET\" (a 8.0 0.0) (b 7.0 4.0)) (((ln 0.0 0.0 20.0 0.0) (ci 10.0 6.0 3.0)) \"_.FILLET\" (a 2.0 0.0) (b 7.0 6.0)) (((ln 0.0 0.0 10.0 0.0) (entmakex (list (cons 0 \"ARC\") (list 10 0.0 5.0 0.0) (cons 40 5.0) (cons 50 0.0) (cons 51 1.5)))) \"_.FILLET\" (a 9.0 0.0) (b 3.54 8.54))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (2.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 3.142 4.712) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (2.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 3.142 4.712) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 2.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (3.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 4.712 0.0) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (10.0 4.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (10.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 4.712 1.571) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (7.0 0.0 0.0) (0.0 0.0 1.0)) (\"CIRCLE\" (10.0 6.0 0.0) 3.0 (0.0 0.0 1.0)) (\"ARC\" (7.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 4.712 0.927) (1.0 2.0 0.0)) ((\"LINE\" (6.325 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (0.0 5.0 0.0) 5.0 (0.0 0.0 1.0) 5.84 1.5) (\"ARC\" (6.325 2.0 0.0) 2.0 (0.0 0.0 1.0) 2.699 4.712) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (2.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 3.142 4.712) (0.0 8.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (2.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 3.142 4.712) (0.0 8.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 2.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (3.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 4.712 0.0) (5.0 4.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (10.0 4.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (10.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 4.712 1.571) (7.0 4.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (7.0 0.0 0.0) (0.0 0.0 1.0)) (\"CIRCLE\" (10.0 6.0 0.0) 3.0 (0.0 0.0 1.0)) (\"ARC\" (7.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 4.712 0.927) (7.0 6.0 0.0)) ((\"LINE\" (6.325 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (0.0 5.0 0.0) 5.0 (0.0 0.0 1.0) 5.84 1.5) (\"ARC\" (6.325 2.0 0.0) 2.0 (0.0 0.0 1.0) 2.699 4.712) (3.54 8.54 0.0)))")
                  ;; FILLET: Polyline; two segments of one, Multiple: only on BricsCAD; too large, and 0
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_R\" 1.0) (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.FILLET\" \"_P\" (a 5.0 0.0)) (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.FILLET\" \"_P\" (a 5.0 0.0)) (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.FILLET\" (a 5.0 0.0) (a 10.0 3.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0) (ln 10.0 0.0 10.0 10.0)) \"_.FILLET\" \"_M\" (a 3.0 0.0) (b 0.0 8.0) (a 7.0 0.0) (c 10.0 8.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_R\" 20.0) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" (a 8.0 0.0) (b 0.0 8.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_R\" 0.0) (((ln 0.0 0.0 10.0 0.0) (ln 5.0 -5.0 5.0 5.0)) \"_.FILLET\" (a 1.0 0.0) (b 5.0 4.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (1.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.414 (10.0 1.0) 0.0 0.0 (10.0 5.0) 0.0 0.414 (9.0 6.0) 0.0 0.0 (1.0 6.0) 0.0 0.414 (0.0 5.0) 0.0 0.0 (0.0 1.0) 0.0 0.414 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.414 (10.0 1.0) 0.0 0.0 (10.0 5.0) 0.0 0.414 (9.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (10.0 0.0 0.0) (10.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 0.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (1.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.414 (10.0 1.0) 0.0 0.0 (10.0 5.0) 0.0 0.414 (9.0 6.0) 0.0 0.0 (1.0 6.0) 0.0 0.414 (0.0 5.0) 0.0 0.0 (0.0 1.0) 0.0 0.414 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.414 (10.0 1.0) 0.0 0.0 (10.0 5.0) 0.0 0.414 (9.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.414 (10.0 1.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LINE\" (1.0 0.0 0.0) (9.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (10.0 1.0 0.0) (10.0 10.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (1.0 1.0 0.0) 1.0 (0.0 0.0 1.0) 3.142 4.712) (\"ARC\" (9.0 1.0 0.0) 1.0 (0.0 0.0 1.0) 4.712 0.0) (10.0 8.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (0.0 8.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 0.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (5.0 4.0 0.0)))")
                  ;; FILLET: a line and a polyline make one; the second parallel line goes to the end of the first
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_R\" 1.0) (((ln 0.0 0.0 0.0 10.0) (pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0)))) \"_.FILLET\" (a 0.0 8.0) (b 5.0 0.0)) (((ln 0.0 0.0 10.0 0.0) (ln 2.0 4.0 8.0 4.0)) \"_.FILLET\" (a 2.0 0.0) (b 7.0 4.0)) (((ln 0.0 0.0 10.0 0.0)) \"_.SCALE\" a \"\" (0.0 0.0) \"_R\" 5.0 \"_P\" (0.0 0.0) (0.0 15.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 10.0) 0.0 0.0 (0.0 1.0) 0.0 0.414 (1.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (8.0 4.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (0.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 1.571 4.712) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (30.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 0.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 10.0) 0.0 0.0 (0.0 1.0) 0.0 0.414 (1.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 4.0 0.0) (8.0 4.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (0.0 2.0 0.0) 2.0 (0.0 0.0 1.0) 1.571 4.712) (7.0 4.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (30.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 15.0 0.0)))")
                  ;; CHAMFER: Distance, Angle, mEthod only on BricsCAD, Polyline and two of its segments
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" \"_D\" 1.0 2.0) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" (b 0.0 8.0) (a 8.0 0.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" \"_A\" 2.0 30.0) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" (a 8.0 0.0) (b 0.0 8.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" \"_E\" \"_D\" (a 8.0 0.0) (b 0.0 8.0)) (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.CHAMFER\" \"_P\" (a 5.0 0.0)) (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.CHAMFER\" (a 5.0 0.0) (a 10.0 3.0)) (((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" \"_T\" \"_N\" (a 8.0 0.0) (b 0.0 8.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.0 0.0) (2.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.155 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (2.0 0.0 0.0) (0.0 1.155 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (1.155 0.0) 0.0 0.0 (8.0 0.0) 0.0 0.0 (10.0 1.155) 0.0 0.0 (10.0 4.0) 0.0 0.0 (8.845 6.0) 0.0 0.0 (2.0 6.0) 0.0 0.0 (0.0 4.845) 0.0 0.0 (0.0 2.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (2.0 0.0 0.0) (0.0 1.155 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.0 0.0) (2.0 0.0 0.0) (0.0 0.0 1.0)) (8.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 1.155 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (2.0 0.0 0.0) (0.0 1.155 0.0) (0.0 0.0 1.0)) (0.0 8.0 0.0)) ((\"LINE\" (1.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 2.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (1.0 0.0 0.0) (0.0 2.0 0.0) (0.0 0.0 1.0)) (0.0 8.0 0.0)) ((\"LWPOLYLINE\" (2.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.0 (10.0 2.0) 0.0 0.0 (10.0 5.0) 0.0 0.0 (8.0 6.0) 0.0 0.0 (1.0 6.0) 0.0 0.0 (0.0 4.0) 0.0 0.0 (0.0 1.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.0 (10.0 2.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (1.0 0.0 0.0) (0.0 2.0 0.0) (0.0 0.0 1.0)) (0.0 8.0 0.0)))")
                  ;; ALIGN by three pairs of points
                  ("(es '((((ln 1.0 0.0 5.0 2.0) (ci 2.0 1.0 1.5)) \"_.ALIGN\" a b \"\" (0.0 0.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 0.0 0.0) (0.0 10.0 0.0) (0.0 -10.0 0.0)) (((ln 1.0 0.0 5.0 2.0) (ci 2.0 1.0 1.5)) \"_.ALIGN\" a b \"\" (0.0 0.0 0.0) (1.0 2.0 3.0) (10.0 0.0 0.0) (11.0 2.0 3.0) (0.0 10.0 0.0) (1.0 2.0 13.0)) (((ln 1.0 0.0 5.0 2.0) (ci 2.0 1.0 1.5)) \"_.ALIGN\" a b \"\" (0.0 0.0 0.0) (0.0 0.0 0.0) (10.0 0.0 0.0) (3.0 4.0 0.0) (3.0 10.0 0.0) (0.0 5.0 5.0))))"
                   "(((\"LINE\" (1.0 0.0 0.0) (5.0 -2.0 0.0) (0.0 0.0 -1.0)) (\"CIRCLE\" (-2.0 -1.0 0.0) 1.5 (0.0 0.0 -1.0)) (1.0 2.0 0.0)) ((\"LINE\" (2.0 2.0 3.0) (6.0 2.0 5.0) (0.0 -1.0 0.0)) (\"CIRCLE\" (3.0 4.0 -2.0) 1.5 (0.0 -1.0 0.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.6 0.8 0.0) (2.177 4.617 1.715) (0.686 -0.514 0.514)) (\"CIRCLE\" (2.0 1.0 0.0) 1.5 (0.686 -0.514 0.514)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (1.0 0.0 0.0) (5.0 -2.0 0.0) (0.0 0.0 -1.0)) (\"CIRCLE\" (-2.0 -1.0 0.0) 1.5 (0.0 0.0 -1.0)) (0.0 -10.0 0.0)) ((\"LINE\" (2.0 2.0 3.0) (6.0 2.0 5.0) (0.0 -1.0 0.0)) (\"CIRCLE\" (3.0 4.0 -2.0) 1.5 (0.0 -1.0 0.0)) (1.0 2.0 13.0)) ((\"LINE\" (0.6 0.8 0.0) (2.177 4.617 1.715) (0.686 -0.514 0.514)) (\"CIRCLE\" (2.0 1.0 0.0) 1.5 (0.686 -0.514 0.514)) (0.0 5.0 5.0)))")
                  ;; FILLET: a line and a middle segment, which drops the rest on BricsCAD; the arcs of a polyline
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.FILLET\" \"_R\" 1.0) (((ln 20.0 6.0 14.0 6.0) (pl 0 '((0.0 0.0) (10.0 0.0) (10.0 4.0) (0.0 4.0)))) \"_.FILLET\" (a 18.0 6.0) (b 10.0 3.0)) (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 4) (70 . 0) (10 0.0 0.0) (42 . 0.0) (10 10.0 0.0) (42 . 0.3) (10 10.0 10.0) (42 . 0.0) (10 0.0 10.0) (42 . 0.0)))) \"_.FILLET\" \"_P\" (a 5.0 0.0)) (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 5) (70 . 0) (10 0.0 0.0) (42 . 0.0) (10 10.0 0.0) (42 . 0.41421356) (10 15.0 5.0) (42 . 0.0) (10 15.0 15.0) (42 . 0.0) (10 0.0 15.0) (42 . 0.0)))) \"_.FILLET\" \"_P\" (a 5.0 0.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (20.0 6.0 0.0) (14.0 6.0 0.0) (0.0 0.0 1.0)) (\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 4.0) 0.0 0.0 (0.0 4.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.441 0.0) 0.0 0.27 (10.31 0.505) 0.0 0.265 (10.31 9.495) 0.0 0.27 (9.441 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.414 (15.0 5.0) 0.0 0.0 (15.0 14.0) 0.0 0.414 (14.0 15.0) 0.0 0.0 (0.0 15.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 5.0) 0.0 -0.414 (11.0 6.0) 0.0 0.0 (20.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.3 (10.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (14.0 0.0) 0.0 0.414 (15.0 1.0) 0.0 0.0 (15.0 14.0) 0.0 0.414 (14.0 15.0) 0.0 0.0 (0.0 15.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)))")
                  ;; CHAMFER: a line and a polyline, by the order of the picks; the arcs of a polyline
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 0.0 0.0 0.0 10.0)) \"_.CHAMFER\" \"_D\" 1.0 2.0) (((ln 0.0 0.0 0.0 10.0) (pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0)))) \"_.CHAMFER\" (a 0.0 8.0) (b 5.0 0.0)) (((ln 0.0 0.0 0.0 10.0) (pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0)))) \"_.CHAMFER\" (b 5.0 0.0) (a 0.0 8.0)) (((ln 20.0 6.0 14.0 6.0) (pl 0 '((0.0 0.0) (10.0 0.0) (10.0 4.0)))) \"_.CHAMFER\" (a 18.0 6.0) (b 10.0 3.0)) (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 5) (70 . 0) (10 0.0 0.0) (42 . 0.0) (10 10.0 0.0) (42 . 0.41421356) (10 15.0 5.0) (42 . 0.0) (10 15.0 15.0) (42 . 0.0) (10 0.0 15.0) (42 . 0.0)))) \"_.CHAMFER\" \"_P\" (a 5.0 0.0)) (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 4) (70 . 0) (10 0.0 0.0) (42 . 0.0) (10 10.0 0.0) (42 . 0.3) (10 10.0 10.0) (42 . 0.0) (10 0.0 10.0) (42 . 0.0)))) \"_.CHAMFER\" \"_P\" (a 5.0 0.0))))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 10.0) 0.0 0.0 (0.0 1.0) 0.0 0.0 (2.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 10.0) 0.0 0.0 (0.0 2.0) 0.0 0.0 (1.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 4.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (20.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.0 (11.414 1.414) 0.0 0.213 (14.293 4.293) 0.0 0.0 (15.0 7.0) 0.0 0.0 (15.0 14.0) 0.0 0.0 (13.0 15.0) 0.0 0.0 (0.0 15.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (9.0 0.0) 0.0 0.0 (10.0 2.0) 0.0 0.2 (10.0 9.0) 0.0 0.0 (8.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (0.0 10.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 10.0) 0.0 0.0 (0.0 1.0) 0.0 0.0 (2.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 10.0) 0.0 0.0 (0.0 2.0) 0.0 0.0 (1.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (0.0 8.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 4.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (20.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (14.0 0.0) 0.0 0.0 (15.0 2.0) 0.0 0.0 (15.0 14.0) 0.0 0.0 (13.0 15.0) 0.0 0.0 (0.0 15.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.3 (10.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+
                                                           +drawing-option-helpers+ +edit-option-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test an-editing-option-the-products-read-differently-warns
  (flet ((warned-p (dialect source)
           (and (search "[edit-option]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+ +drawing-option-helpers+ +edit-option-helpers+ source)))) t)))
    (dolist (case '(("(es '((((ln 0.0 0.0 4.0 0.0) (ln 4.0 0.0 4.0 5.0)) \"_.JOIN\" a b \"\")))" t)
                    ("(es '((((ln 0.0 0.0 4.0 0.0) (ln 6.0 0.0 10.0 0.0)) \"_.JOIN\" a b \"\")))" nil)
                    ("(es '((((ln 0.0 0.0 4.0 0.0)) \"_.COPY\" a \"\" (0.0 0.0) (3.0 4.0))))" nil)))
      (destructuring-bind (source expected) case
        (dolist (dialect '(:autocad-2022 :bricscad-v27))
          (is (eq expected (warned-p dialect source)) "~A: ~A" dialect source))))))

(test trim-extend-and-break-cut-every-kind-of-curve
  ;; probes/sunset/probe-trim-extend.lsp to -3: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; TRIM of lines: a part, the middle, Undo, eRase; Edge
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 3.0 -5.0 3.0 5.0) (ln 7.0 -5.0 7.0 5.0)) \"_.TRIM\" \"_T\" b c \"\" (a 1.0 0.0) (a 9.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 3.0 -5.0 3.0 5.0) (ln 7.0 -5.0 7.0 5.0)) \"_.TRIM\" \"_T\" b c \"\" (a 5.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 3.0 -5.0 3.0 5.0) (ln 7.0 -5.0 7.0 5.0)) \"_.TRIM\" \"_T\" b c \"\" (a 1.0 0.0) \"_U\" \"\") (((ln 0.0 0.0 10.0 0.0) (ln 3.0 -5.0 3.0 5.0) (ln 7.0 -5.0 7.0 5.0)) \"_.TRIM\" \"_T\" b c \"\" \"_R\" b \"\" (a 5.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 3.0 2.0 3.0 5.0)) \"_.TRIM\" \"_T\" b \"\" (a 1.0 0.0) \"_E\" \"_E\" (a 1.0 0.0) \"_E\" \"_N\" \"\")))"
                   "(((\"LINE\" (3.0 0.0 0.0) (7.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (3.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 2.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (3.0 0.0 0.0) (7.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)) ((\"LINE\" (7.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"LINE\" (3.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 2.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)))")
                  ;; edges that touch, that are cut themselves; Fence and Crossing
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 5.0 -5.0 5.0 0.0)) \"_.TRIM\" \"_T\" b \"\" (a 1.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 5.0 -5.0 5.0 5.0)) \"_.TRIM\" \"_T\" a b \"\" (a 1.0 0.0) (b 5.0 4.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 0.0 1.0 10.0 1.0) (ln 5.0 -5.0 5.0 5.0)) \"_.TRIM\" \"_T\" c \"\" \"_F\" (2.0 -1.0) (2.0 2.0) \"\" \"\") (((ln 0.0 0.0 10.0 0.0) (ln 0.0 1.0 10.0 1.0) (ln 5.0 -5.0 5.0 5.0)) \"_.TRIM\" \"_T\" c \"\" \"_C\" (1.0 -1.0) (2.0 2.0) \"\")))"
                   "(((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 1.0 0.0) (10.0 1.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 1.0 0.0) (10.0 1.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 -1.0 0.0)))"
                   "(((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)) ((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (5.0 4.0 0.0)) ((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 1.0 0.0) (10.0 1.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (2.0 2.0 0.0)) ((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 1.0 0.0) (10.0 1.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (2.0 2.0 0.0)))")
                  ;; TRIM of circles and arcs, rays, xlines and ellipses
                  ("(es '((((ci 0.0 0.0 5.0) (ln -8.0 0.0 8.0 0.0) (ln 0.0 -8.0 0.0 8.0)) \"_.TRIM\" \"_T\" b \"\" (a 0.0 5.0) \"\") (((ci 0.0 0.0 5.0) (ln -8.0 0.0 8.0 0.0) (ln 0.0 -8.0 0.0 8.0)) \"_.TRIM\" \"_T\" b c \"\" (a 3.5355 3.5355) \"\") (((ci 0.0 0.0 5.0) (ln 0.0 0.0 8.0 0.0)) \"_.TRIM\" \"_T\" b \"\" (a 0.0 5.0) \"\") (((ar 5.0 0.0 3.0) (ln 3.0 0.0 3.0 8.0) (ln -3.0 0.0 -3.0 8.0)) \"_.TRIM\" \"_T\" b c \"\" (a 0.0 5.0) \"\") (((entmakex '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (ln 3.0 -5.0 3.0 5.0) (ln 7.0 -5.0 7.0 5.0)) \"_.TRIM\" \"_T\" b c \"\" (a 5.0 0.0) \"\") (((entmakex '((0 . \"RAY\") (100 . \"AcDbEntity\") (100 . \"AcDbRay\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (ln 3.0 -5.0 3.0 5.0)) \"_.TRIM\" \"_T\" b \"\" (a 5.0 0.0) \"\") (((entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 8.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.283185307179586))) (ln -9.0 0.0 9.0 0.0)) \"_.TRIM\" \"_T\" b \"\" (a 0.0 4.0) \"\")))"
                   "(((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 3.142 0.0) (\"LINE\" (-8.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 -8.0 0.0) (0.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 1.571 0.0) (\"LINE\" (-8.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 -8.0 0.0) (0.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 0.927) (\"LINE\" (3.0 0.0 0.0) (3.0 8.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (-3.0 0.0 0.0) (-3.0 8.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 2.214 3.0) (1.0 2.0 0.0)) ((\"RAY\" (3.0 0.0 0.0) (-1.0 0.0 0.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (\"RAY\" (7.0 0.0 0.0) (1.0 0.0 0.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 6.283) (\"LINE\" (-9.0 0.0 0.0) (9.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 3.142 0.0) (\"LINE\" (-8.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 -8.0 0.0) (0.0 8.0 0.0) (0.0 0.0 1.0)) (0.0 5.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 1.571 0.0) (\"LINE\" (-8.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (0.0 -8.0 0.0) (0.0 8.0 0.0) (0.0 0.0 1.0)) (3.536 3.536 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"LINE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 5.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 0.927) (\"LINE\" (3.0 0.0 0.0) (3.0 8.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (-3.0 0.0 0.0) (-3.0 8.0 0.0) (0.0 0.0 1.0)) (\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 2.214 3.0) (0.0 5.0 0.0)) ((\"RAY\" (3.0 0.0 0.0) (-1.0 0.0 0.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (7.0 -5.0 0.0) (7.0 5.0 0.0) (0.0 0.0 1.0)) (\"RAY\" (7.0 0.0 0.0) (1.0 0.0 0.0)) (5.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (3.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (3.0 -5.0 0.0) (3.0 5.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 6.283) (\"LINE\" (-9.0 0.0 0.0) (9.0 0.0 0.0) (0.0 0.0 1.0)) (0.0 4.0 0.0)))")
                  ;; TRIM of polylines; a closed one met once
                  ("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln 5.0 -2.0 5.0 8.0)) \"_.TRIM\" \"_T\" b \"\" (a 10.0 3.0) \"\") (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln 5.0 -2.0 5.0 8.0)) \"_.TRIM\" \"_T\" b \"\" (a 10.0 3.0) \"\") (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln 5.0 -2.0 5.0 8.0)) \"_.TRIM\" \"_T\" b \"\" (a 0.0 3.0) \"\") (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln 5.0 -2.0 5.0 2.0)) \"_.TRIM\" \"_T\" b \"\" (a 10.0 3.0) \"\") (((ln -5.0 3.0 15.0 3.0) (pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.TRIM\" \"_T\" b \"\" (a 5.0 3.0) \"\") (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 4) (70 . 0) (10 0.0 0.0) (42 . 0.0) (10 10.0 0.0) (42 . 1.0) (10 10.0 10.0) (42 . 0.0) (10 0.0 10.0) (42 . 0.0))) (ln 10.0 5.0 20.0 5.0)) \"_.TRIM\" \"_T\" b \"\" (a 2.0 0.0) \"\")))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 8.0 0.0) (0.0 0.0 1.0)) (\"LWPOLYLINE\" (5.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (5.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (5.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 2.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (-5.0 3.0 0.0) (0.0 3.0 0.0) (0.0 0.0 1.0)) (\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (10.0 3.0 0.0) (15.0 3.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (15.0 5.0) 0.0 0.414 (10.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (10.0 5.0 0.0) (20.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 8.0 0.0) (0.0 0.0 1.0)) (\"LWPOLYLINE\" (5.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LWPOLYLINE\" (5.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 8.0 0.0) (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LWPOLYLINE\" (5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (5.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 8.0 0.0) (0.0 0.0 1.0)) (0.0 3.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (5.0 -2.0 0.0) (5.0 2.0 0.0) (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LINE\" (-5.0 3.0 0.0) (0.0 3.0 0.0) (0.0 0.0 1.0)) (\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (10.0 3.0 0.0) (15.0 3.0 0.0) (0.0 0.0 1.0)) (5.0 3.0 0.0)) ((\"LWPOLYLINE\" (15.0 5.0) 0.0 0.414 (10.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (10.0 5.0 0.0) (20.0 5.0 0.0) (0.0 0.0 1.0)) (2.0 0.0 0.0)))")
                  ;; EXTEND: lines, arcs, a ray, an ellipse; not a closed polyline
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 15.0 -5.0 15.0 5.0) (ln 12.0 -5.0 12.0 5.0)) \"_.EXTEND\" \"_T\" b c \"\" (a 9.0 0.0) (a 9.0 0.0) \"_U\" \"\") (((ln 0.0 0.0 10.0 0.0) (ci 20.0 0.0 5.0)) \"_.EXTEND\" \"_T\" b \"\" (a 9.0 0.0) (a 14.0 0.0) \"\") (((ar 5.0 0.0 1.0) (ln -8.0 0.0 0.0 0.0)) \"_.EXTEND\" \"_T\" b \"\" (a 3.0 4.0) \"\") (((ar 5.0 0.0 1.0) (ln -8.0 0.0 0.0 0.0)) \"_.EXTEND\" \"_T\" b \"\" (a 5.0 0.0) \"\") (((entmakex '((0 . \"RAY\") (100 . \"AcDbEntity\") (100 . \"AcDbRay\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (ln -5.0 -5.0 -5.0 5.0)) \"_.EXTEND\" \"_T\" b \"\" (a 1.0 0.0) \"\") (((entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 8.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 1.0))) (ln -9.0 0.0 0.0 0.0)) \"_.EXTEND\" \"_T\" b \"\" (a 4.32 3.366) \"\") (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln -5.0 -5.0 -5.0 5.0)) \"_.EXTEND\" \"_T\" b \"\" (a 1.0 0.0) \"\")))"
                   "(((\"LINE\" (0.0 0.0 0.0) (12.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (15.0 -5.0 0.0) (15.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (12.0 -5.0 0.0) (12.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (25.0 0.0 0.0) (0.0 0.0 1.0)) (\"CIRCLE\" (20.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 3.142) (\"LINE\" (-8.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 3.142 1.0) (\"LINE\" (-8.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"RAY\" (-5.0 0.0 0.0) (1.0 0.0 0.0)) (\"LINE\" (-5.0 -5.0 0.0) (-5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 3.142) (\"LINE\" (-9.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -5.0 0.0) (-5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LINE\" (0.0 0.0 0.0) (12.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (15.0 -5.0 0.0) (15.0 5.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (12.0 -5.0 0.0) (12.0 5.0 0.0) (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (25.0 0.0 0.0) (0.0 0.0 1.0)) (\"CIRCLE\" (20.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (14.0 0.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 0.0 3.142) (\"LINE\" (-8.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 1.0)) (3.0 4.0 0.0)) ((\"ARC\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0) 3.142 1.0) (\"LINE\" (-8.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"RAY\" (-5.0 0.0 0.0) (1.0 0.0 0.0)) (\"LINE\" (-5.0 -5.0 0.0) (-5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 3.142) (\"LINE\" (-9.0 0.0 0.0) (0.0 0.0 0.0) (0.0 0.0 1.0)) (4.32 3.366 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -5.0 0.0) (-5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)))")
                  ;; EXTEND of polylines, at the end that is nearer along them, and in an arc
                  ("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln -5.0 -2.0 -5.0 8.0)) \"_.EXTEND\" \"_T\" b \"\" (a 1.0 0.0) \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln -5.0 -2.0 -5.0 8.0)) \"_.EXTEND\" \"_T\" b \"\" (a 10.0 5.0) \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (2.0 6.0) (2.0 1.0))) (ln -5.0 -2.0 20.0 -2.0) (ln -5.0 -2.0 -5.0 8.0)) \"_.EXTEND\" \"_T\" b c \"\" (a 9.0 0.0) \"\") (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 10.0 0.0) (42 . 0.41421356) (10 15.0 5.0))) (ln 0.0 8.0 20.0 8.0)) \"_.EXTEND\" \"_T\" b \"\" (a 14.9 4.0) \"\")))"
                   "(((\"LWPOLYLINE\" (-5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (-5.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (-5.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (-5.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (-5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (2.0 6.0) 0.0 0.0 (2.0 1.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (20.0 -2.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (-5.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.618 (14.0 8.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (0.0 8.0 0.0) (20.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LWPOLYLINE\" (-5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (-5.0 8.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (-5.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (-5.0 8.0 0.0) (0.0 0.0 1.0)) (10.0 5.0 0.0)) ((\"LWPOLYLINE\" (-5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (2.0 6.0) 0.0 0.0 (2.0 1.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (20.0 -2.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (-5.0 -2.0 0.0) (-5.0 8.0 0.0) (0.0 0.0 1.0)) (9.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.618 (14.0 8.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (0.0 8.0 0.0) (20.0 8.0 0.0) (0.0 0.0 1.0)) (14.9 4.0 0.0)))")
                  ;; BREAK of polylines, an xline and an ellipse
                  ("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.BREAK\" (a 3.0 0.0) (10.0 3.0)) (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.BREAK\" (a 3.0 6.0) (-5.0 6.0)) (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.BREAK\" (a 10.0 3.0) (3.0 0.0)) (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.BREAK\" (a 3.0 0.0) \"@\") (((entmakex '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))) \"_.BREAK\" (a 3.0 0.0) (7.0 0.0)) (((entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 8.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.283185307179586)))) \"_.BREAK\" (a 8.0 0.0) (0.0 4.0))))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (3.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 3.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (3.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (-5.0 6.0 0.0)) ((\"LWPOLYLINE\" (10.0 3.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0) 0.0 0.0 (3.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (3.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (1.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (3.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"RAY\" (3.0 0.0 0.0) (-1.0 0.0 0.0)) (\"RAY\" (7.0 0.0 0.0) (1.0 0.0 0.0)) (7.0 0.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 6.283) (0.0 4.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (3.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 3.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 3.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (3.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (-5.0 6.0 0.0)) ((\"LWPOLYLINE\" (10.0 3.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0) 0.0 0.0 (3.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (3.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (3.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (3.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (3.0 0.0 0.0)) ((\"RAY\" (3.0 0.0 0.0) (-1.0 0.0 0.0)) (\"RAY\" (7.0 0.0 0.0) (1.0 0.0 0.0)) (7.0 0.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 6.283) (0.0 4.0 0.0)))")
                  ;; BREAK of an ellipse over its start, and at one point: a closed polyline and a circle
                  ("(es '((((entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 8.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.283185307179586)))) \"_.BREAK\" (a 0.0 -4.0) (0.0 4.0)) (((entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 8.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.283185307179586)))) \"_.BREAK\" (a 0.0 4.0) (8.0 0.0)) (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.BREAK\" (a 5.0 0.0) (5.0 0.0)) (((ci 0.0 0.0 5.0)) \"_.BREAK\" (a 5.0 0.0) (5.0 0.0))))"
                   "(((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 7.854) (0.0 4.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 1.571) (8.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)))"
                   "(((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 4.712) (0.0 4.0 0.0)) ((\"ELLIPSE\" (0.0 0.0 0.0) (8.0 0.0 0.0) (0.0 0.0 1.0) 0.5 1.571) (8.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (5.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)) ((\"CIRCLE\" (0.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (5.0 0.0 0.0)))")
                  ;; what is at another height, or sloping; Crossing from either corner
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (entmakex (list (cons 0 \"LINE\") (list 10 5.0 -5.0 3.0) (list 11 5.0 5.0 3.0)))) \"_.TRIM\" \"_T\" b \"\" (a 1.0 0.0) \"\") (((entmakex (list (cons 0 \"LINE\") (list 10 0.0 0.0 0.0) (list 11 10.0 0.0 10.0))) (ln 5.0 -5.0 5.0 5.0)) \"_.TRIM\" \"_T\" b \"\" (a 1.0 0.0) \"\") (((ln 0.0 0.0 10.0 0.0) (ln 5.0 -5.0 5.0 5.0)) \"_.TRIM\" \"_T\" b \"\" \"_C\" (6.0 1.0) (4.0 -1.0) \"\")))"
                   "(((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 3.0) (5.0 5.0 3.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (5.0 0.0 5.0) (10.0 0.0 10.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (6.0 1.0 0.0)))"
                   "(((\"LINE\" (5.0 0.0 0.0) (10.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 3.0) (5.0 5.0 3.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)) ((\"LINE\" (5.0 0.0 5.0) (10.0 0.0 10.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (1.0 0.0 0.0)) ((\"LINE\" (0.0 0.0 0.0) (5.0 0.0 0.0) (0.0 0.0 1.0)) (\"LINE\" (5.0 -5.0 0.0) (5.0 5.0 0.0) (0.0 0.0 1.0)) (4.0 -1.0 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+
                                                           +drawing-option-helpers+ +edit-option-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test trimming-by-an-edge-that-changed-warns
  (dolist (case '(("(es '((((ln 0.0 0.0 10.0 0.0) (ln 5.0 -5.0 5.0 5.0)) \"_.TRIM\" \"_T\" a b \"\" (a 1.0 0.0) (b 5.0 4.0) \"\")))" t)
                  ("(es '((((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (ln 5.0 -2.0 5.0 2.0)) \"_.TRIM\" \"_T\" b \"\" (a 10.0 3.0) \"\")))" t)
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 3.0 -5.0 3.0 5.0) (ln 7.0 -5.0 7.0 5.0)) \"_.TRIM\" \"_T\" b c \"\" (a 1.0 0.0) (a 9.0 0.0) \"\")))" nil)
                  ("(es '((((entmakex '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 8.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.283185307179586)))) \"_.BREAK\" (a 0.0 -4.0) (0.0 4.0))))" t)))
    (destructuring-bind (source expected) case
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (is (eq expected (and (search "[edit-option]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+
                                                                     +drawing-option-helpers+ +edit-option-helpers+ source))))
                              t))
            "~A: ~A" dialect source)))))

(test pedit-takes-several-undoes-and-edits-vertices
  ;; probes/sunset/probe-pedit-options.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; Multiple: lines and an arc, joined where they meet, closed when they come back; Width; a circle
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\"  \"\") (((ln 0.0 0.0 10.0 0.0) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" \"_M\" b a \"\" \"_Y\" \"_J\" 0.0 \"\") (((ln 0.0 0.0 10.0 0.0) (ln 10.0 0.0 10.0 6.0) (ln 10.0 6.0 0.0 0.0)) \"_.PEDIT\" \"_M\" a b c \"\" \"_Y\" \"_J\" 0.0 \"\") (((ln 0.0 0.0 5.0 0.0) (entmakex (list (cons 0 \"ARC\") (list 10 5.0 5.0 0.0) (cons 40 5.0) (cons 50 4.71238898038469) (cons 51 0.0)))) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" 0.0 \"\") (((ln 0.0 0.0 10.0 0.0) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" 0.0 \"_W\" 0.5 \"\") (((ln 0.0 0.0 10.0 0.0) (ci 20.0 0.0 5.0) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" \"_M\" a b c \"\" \"_Y\" \"_J\" 0.0 \"\")))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.414 (10.0 5.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.5 0.0 (10.0 0.0) 0.5 0.0 (10.0 6.0) 0.5 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"CIRCLE\" (20.0 0.0 0.0) 5.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (5.0 0.0) 0.0 0.414 (10.0 5.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.5 0.0 (10.0 0.0) 0.5 0.0 (10.0 6.0) 0.5 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (25.0 0.0) 0.0 1.0 (15.0 0.0) 0.0 1.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))")
                  ;; Join over a gap: Extend, Add and Both, also of lines that never meet
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 11.0 1.0 11.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" \"_J\" \"_E\" 0.5 \"\") (((ln 0.0 0.0 10.0 0.0) (ln 11.0 1.0 11.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" \"_J\" \"_E\" 3.0 \"\") (((ln 0.0 0.0 10.0 0.0) (ln 11.0 1.0 11.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" \"_J\" \"_A\" 3.0 \"\") (((ln 0.0 0.0 10.0 0.0) (ln 12.0 0.0 20.0 0.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" \"_J\" \"_E\" 3.0 \"\") (((ln 0.0 0.0 10.0 0.0) (ln 12.0 0.0 20.0 0.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" \"_J\" \"_B\" 3.0 \"\") (((ln 0.0 0.0 11.0 0.0) (ln 10.0 -1.0 10.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" \"_J\" \"_E\" 3.0 \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0))) (pl 0 '((20.0 7.0) (11.0 7.0)))) \"_.PEDIT\" \"_M\" a b \"\" \"_J\" \"_J\" \"_E\" 3.0 \"\")))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (11.0 1.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (11.0 0.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (11.0 1.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (12.0 0.0) 0.0 0.0 (20.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (12.0 0.0) 0.0 0.0 (20.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 7.0) 0.0 0.0 (20.0 7.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (11.0 1.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (11.0 0.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (11.0 1.0) 0.0 0.0 (11.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (12.0 0.0) 0.0 0.0 (20.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (12.0 0.0) 0.0 0.0 (20.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 7.0) 0.0 0.0 (20.0 7.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)))")
                  ;; Undo: of a join, of a width, of two options
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" 0.0 \"_U\" \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_W\" 0.5 \"_C\" \"_U\" \"_U\" \"\") (((pl 0 (quote ((0.0 0.0) (10.0 0.0)))) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" a \"_J\" b \"\" \"_U\" \"\")))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.5 0.0 (10.0 0.0) 0.5 0.0 (10.0 6.0) 0.5 0.0 (0.0 6.0) 0.5 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LINE\" (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 0.0 1.0)) (1.0 2.0 0.0)))")
                  ;; Edit vertex: Next, Previous, Move, Insert, Width
                  ("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_N\" \"_P\" \"_M\" (12.0 -1.0) \"_X\" \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_I\" (5.0 -3.0) \"_M\" (1.0 1.0) \"_X\" \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_W\" 0.5 \"\" \"_X\" \"\") (((pl 1 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_N\" \"_N\" \"_N\" \"_M\" (1.0 1.0) \"_X\" \"\")))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (12.0 -1.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (12.0 -1.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (1.0 1.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 1.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.5 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (1.0 1.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 1.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (12.0 -1.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (12.0 -1.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (1.0 1.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 1.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.5 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (10.0 0.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (1.0 1.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 1.0 0.0)))")
                  ;; Edit vertex: Straighten, Break, Tangent, and Undo of it all
                  ("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_S\" \"_N\" \"_N\" \"_G\" \"_X\" \"\") (((entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 4) (70 . 0) (10 0.0 0.0) (42 . 0.0) (10 10.0 0.0) (42 . 0.3) (10 10.0 10.0) (42 . 0.0) (10 0.0 10.0) (42 . 0.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_S\" \"_G\" \"_X\" \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_B\" \"_G\" \"_X\" \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_B\" \"_N\" \"_G\" \"_X\" \"\") (((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_M\" (1.0 1.0) \"_N\" \"_M\" (12.0 -1.0) \"_X\" \"_U\" \"\")))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (12.0 -1.0 0.0)))"
                   "(((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 10.0) 0.0 0.0 (0.0 10.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (0.0 0.0 1.0)) (\"LWPOLYLINE\" (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (1.0 2.0 0.0)) ((\"LWPOLYLINE\" (0.0 0.0) 0.0 0.0 (10.0 0.0) 0.0 0.0 (10.0 6.0) 0.0 0.0 (0.0 6.0) 0.0 0.0 (0.0 0.0 1.0)) (12.0 -1.0 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+
                                                           +drawing-option-helpers+ +edit-option-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test a-pedit-option-the-products-read-differently-warns
  (dolist (case '(("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_W\" 0.5 \"_C\" \"_U\" \"_U\" \"\")))" t)
                  ("(es '((((pl 0 '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0)))) \"_.PEDIT\" a \"_E\" \"_N\" \"_W\" 0.5 \"\" \"_X\" \"\")))" t)
                  ("(es '((((ln 0.0 0.0 10.0 0.0) (ln 10.0 0.0 10.0 6.0)) \"_.PEDIT\" \"_M\" a b \"\" \"_Y\" \"_J\" 0.0 \"\")))" nil)))
    (destructuring-bind (source expected) case
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (is (eq expected (and (search "[edit-option]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ +viewport-helpers+ +last-point-helpers+
                                                                     +drawing-option-helpers+ +edit-option-helpers+ source))))
                              t))
            "~A: ~A" dialect source)))))

(test the-tangent-of-a-vertex-makes-an-old-polyline-on-bricscad
  (loop for (dialect expected) in '((:autocad-2022 "(\"LWPOLYLINE\" nil)") (:bricscad-v27 "(\"POLYLINE\" (2 0.785))"))
        do (is (string-equal expected
                             (%activex-print dialect
                                             (concatenate 'string +property-objects+
                                                          "(progn (setq a (entmakex (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 2) '(70 . 0) '(10 0.0 0.0) '(10 5.0 0.0)))) (command \"_.PEDIT\" a \"_E\" \"_T\" 45.0 \"_X\" \"\") (list (cdr (assoc 0 (entget a))) (if (setq v (entnext a)) (list (cdr (assoc 70 (entget v))) (/ (fix (* 1000.0 (cdr (assoc 50 (entget v))))) 1000.0)))))")))
               "~A" dialect)))

(test a-viewport-with-a-boundary-follows-it
  ;; probes/sunset/probe-mview-options.lsp, -2 and -3: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; Object: a circle, that the viewport follows; it goes with the viewport, and comes back
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"CIRCLE\") (67 . 1) (10 50.0 50.0 0.0) (40 . 10.0)))) (command \"_.MVIEW\" \"_O\" c) (setq v (entlast) r (list (cl v) (equal v (gr 330 c)))) (command \"_.MOVE\" c \"\" '(0.0 0.0) '(5.0 5.0)) (setq r (cons (cl v) r)) (entmod (subst '(40 . 4.0) (assoc 40 (entget c)) (entget c))) (setq r (cons (cl v) r)) (command \"_.MOVE\" v \"\" '(0.0 0.0) '(7.0 0.0)) (setq r (cons (list (rnd (gr 10 v)) (rnd (gr 10 c))) r)) (vla-move (vlax-ename->vla-object v) (vlax-3d-point 0.0 0.0 0.0) (vlax-3d-point 0.0 5.0 0.0)) (setq r (cons (list (rnd (gr 10 v)) (rnd (gr 10 c))) r)) (entdel v) (setq r (cons (list (ty v) (ty c)) r)) (entdel v) (setq r (cons (list (ty v) (ty c)) r)) (command \"_.ERASE\" c \"\") (list r (ty v) (ty c))"
                   "(((\"VIEWPORT\" \"CIRCLE\") (nil nil) ((55.0 55.0 0.0) (55.0 55.0 0.0)) ((55.0 55.0 0.0) (55.0 55.0 0.0)) ((2 (55.0 55.0 0.0) 8.0 (10.0 5.0 0.0) 8.711) 885312 \"CIRCLE\" (0.0 0.0 0.0)) ((2 (55.0 55.0 0.0) 20.0 (10.0 5.0 0.0) 21.777) 885312 \"CIRCLE\" (0.0 0.0 0.0)) ((2 (50.0 50.0 0.0) 20.0 (10.0 5.0 0.0) 21.777) 885312 \"CIRCLE\" (0.0 0.0 0.0)) T) nil nil)"
                   "(((\"VIEWPORT\" \"CIRCLE\") (NIL NIL) ((62.0 55.0 0.0) (62.0 55.0 0.0)) ((62.0 55.0 0.0) (62.0 55.0 0.0)) ((3 (55.0 55.0 0.0) 8.0 (0.0 0.0 0.0) 8.16) 884832 \"CIRCLE\" (10.0 5.0 0.0)) ((3 (55.0 55.0 0.0) 20.0 (10.0 5.0 0.0) 20.4) 884832 \"CIRCLE\" (0.0 0.0 0.0)) ((3 (50.0 50.0 0.0) 20.0 (10.0 5.0 0.0) 20.4) 884832 \"CIRCLE\" (0.0 0.0 0.0)) T) NIL NIL)")
                  ;; Object: curves that are not closed, one that is a boundary, an old polyline
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (67 . 1) (100 . \"AcDbSpline\") (70 . 8) (71 . 3) (72 . 8) (73 . 4) (74 . 0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 20.0 0.0 0.0) (10 20.0 20.0 0.0) (10 0.0 20.0 0.0)))) (command \"_.MVIEW\" \"_O\" c) (list (al))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"SPLINE\"))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"SPLINE\" \"VIEWPORT\"))")
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (67 . 1) (100 . \"AcDbSpline\") (70 . 8) (71 . 3) (72 . 8) (73 . 4) (74 . 0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 20.0 0.0 0.0) (10 20.0 20.0 0.0) (10 0.0 0.0 0.0)))) (command \"_.MVIEW\" \"_O\" c) (list (al) (cl (entlast)))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"SPLINE\" \"VIEWPORT\") ((2 (7.5 4.444 0.0) 8.889 (10.0 5.0 0.0) 13.298) 885312 \"SPLINE\" (0.0 0.0 0.0)))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"SPLINE\" \"VIEWPORT\") ((3 (7.5 4.444 0.0) 8.889 (10.0 5.0 0.0) 12.089) 884832 \"SPLINE\" (0.0 0.0 0.0)))")
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"LINE\") (67 . 1) (10 1.0 1.0 0.0) (11 9.0 9.0 0.0)))) (setq d (entmakex '((0 . \"CIRCLE\") (67 . 1) (10 50.0 50.0 0.0) (40 . 10.0)))) (command \"_.MVIEW\" \"_O\" c d) (command \"_.MVIEW\" \"_O\" d) (list (al))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"LINE\" \"CIRCLE\" \"VIEWPORT\"))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"LINE\" \"CIRCLE\" \"VIEWPORT\"))")
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"POLYLINE\") (67 . 1) (66 . 1) (10 0.0 0.0 0.0) (70 . 1)))) (foreach p '((0.0 0.0 0.0) (20.0 0.0 0.0) (10.0 20.0 0.0)) (entmake (list '(0 . \"VERTEX\") '(67 . 1) (cons 10 p)))) (entmake '((0 . \"SEQEND\") (67 . 1))) (command \"_.MVIEW\" \"_O\" c) (list (al) (cl (entlast)))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"LWPOLYLINE\" \"VIEWPORT\") ((2 (10.0 10.0 0.0) 20.0 (10.0 5.0 0.0) 21.777) 885312 \"LWPOLYLINE\" (0.0 0.0 0.0)))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"POLYLINE\" \"VIEWPORT\") ((3 (10.0 10.0 0.0) 20.0 (10.0 5.0 0.0) 20.4) 884832 \"POLYLINE\" (0.0 0.0 0.0)))")
                  ;; Polygonal, with arcs, closed when it ends
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" \"_P\" '(10.0 100.0) '(30.0 100.0) \"_A\" '(30.0 120.0) \"_L\" '(10.0 120.0) \"\") (setq v (entlast) c (gr 340 v)) (list (cl v) (gr 70 c) (mapcar (quote cdr) (vl-remove-if-not (quote (lambda (g) (member (car g) (quote (10 42))))) (entget c))))"
                   "(((2 (25.0 110.0 0.0) 20.0 (10.0 5.0 0.0) 14.1) 885312 \"LWPOLYLINE\" (0.0 0.0 0.0)) 1 ((10.0 100.0) 0.0 (30.0 100.0) 1.0 (30.0 120.0) 0.0 (10.0 120.0) 0.0))"
                   "(((3 (25.0 110.0 0.0) 20.0 (10.0 5.0 0.0) 13.6) 884832 \"LWPOLYLINE\" (0.0 0.0 0.0)) 1 ((10.0 100.0) 0.0 (30.0 100.0) 1.0 (30.0 120.0) 0.0 (10.0 120.0) 0.0))")
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" \"_P\" '(10.0 100.0) '(30.0 100.0) \"\") (al)"
                   "(\"VIEWPORT\" \"VIEWPORT\")"
                   "(\"VIEWPORT\" \"VIEWPORT\")")
                  ;; Restore of saved viewports, on AutoCAD; Shadeplot too
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setvar \"TILEMODE\" 1) (command \"_.-VPORTS\" \"2\" \"_V\") (command \"_.-VPORTS\" \"_S\" \"PAIR\") (command \"_.-VPORTS\" \"_SI\") (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" \"_R\" \"PAIR\" '(10.0 130.0) '(50.0 150.0)) (mapcar (quote (lambda (e) (rnd (cdr (sh e))))) (cddr (vps)))"
                   "((3 (40.0 140.0 0.0) 20.0 (10.0 5.0 0.0) 21.777) (2 (20.0 140.0 0.0) 20.0 (10.0 5.0 0.0) 21.777))"
                   "((3 (30.0 140.0 0.0) 20.0 (10.0 5.0 0.0) 10.2))")
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" '(160.0 100.0) '(180.0 120.0)) (setq v (entlast) r nil) (foreach k (quote (\"_H\" \"_W\" \"_A\")) (command \"_.MVIEW\" \"_S\" k v \"\") (setq r (cons (list (gr 170 v) (logand 2048 (gr 90 v))) r))) r"
                   "((0 0) (1 0) (2 2048))"
                   "((0 0) (0 0) (0 0))")
                  ;; VPCLIP: what is seen stays in its place; the old boundary; Delete
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" '(100.0 10.0) '(140.0 30.0)) (setq c (entmakex '((0 . \"CIRCLE\") (67 . 1) (10 120.0 20.0 0.0) (40 . 5.0)))) (setq v (entlast)) (setq v (cadr (reverse (vps)))) (setq v (last (vps))) (command \"_.VPCLIP\" v c) (setq r (list (cl v))) (command \"_.VPCLIP\" v \"_P\" '(100.0 10.0) '(120.0 10.0) '(110.0 30.0) \"_C\") (setq r (cons (list (cl v) (ty c)) r)) (command \"_.VPCLIP\" v \"_D\") (list r (cl v) (al))"
                   "(((((2 (110.0 20.0 0.0) 20.0 (4.556 5.0 0.0) 10.888) 885312 \"LWPOLYLINE\" (0.0 0.0 0.0)) \"CIRCLE\") ((2 (120.0 20.0 0.0) 10.0 (10.0 5.0 0.0) 5.444) 885312 \"CIRCLE\" (0.0 0.0 0.0))) ((2 (110.0 20.0 0.0) 20.0 (4.556 5.0 0.0) 10.888) 819776 nil (0.0 0.0 0.0)) (\"VIEWPORT\" \"VIEWPORT\" \"VIEWPORT\" \"CIRCLE\"))"
                   "(((((3 (110.0 20.0 0.0) 20.0 (0.0 0.0 0.0) 10.2) 884832 \"LWPOLYLINE\" (4.9 5.0 0.0)) NIL) ((3 (120.0 20.0 0.0) 10.0 (0.0 0.0 0.0) 5.1) 884832 \"CIRCLE\" (10.0 5.0 0.0))) ((3 (110.0 20.0 0.0) 20.0 (0.0 0.0 0.0) 10.2) 819296 NIL (4.9 5.0 0.0)) (\"VIEWPORT\" \"VIEWPORT\" \"VIEWPORT\"))")
                  ;; a copy of the layout has its own boundary
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"CIRCLE\") (67 . 1) (10 50.0 50.0 0.0) (40 . 10.0)))) (command \"_.MVIEW\" \"_O\" c) (command \"_.-LAYOUT\" \"_C\" \"Layout1\" \"TWO\") (command \"_.-LAYOUT\" \"_S\" \"TWO\") (setq v (last (vps))) (list (al) (cl v) (equal c (gr 340 v)) (equal v (gr 330 (gr 340 v))))"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"CIRCLE\" \"VIEWPORT\") ((3 (50.0 50.0 0.0) 20.0 (10.0 5.0 0.0) 21.777) 885312 \"CIRCLE\" (0.0 0.0 0.0)) nil T)"
                   "((\"VIEWPORT\" \"VIEWPORT\" \"CIRCLE\" \"VIEWPORT\") ((3 (50.0 50.0 0.0) 20.0 (10.0 5.0 0.0) 20.4) 884832 \"CIRCLE\" (0.0 0.0 0.0)) NIL T)")
                  ;; a number of a block *Paper_Space<n> counts the blocks
                  ("(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (ml) (setvar \"TILEMODE\" 0) (entmake '((0 . \"BLOCK\") (2 . \"BB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (command \"_.-LAYOUT\" \"_N\" \"NEW\") (vla-get-name (vla-get-block (vla-item (vla-get-layouts doc) \"NEW\")))"
                   "\"*Paper_Space3\""
                   "\"*Paper_Space3\"")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test a-boundary-the-products-take-differently-warns
  (dolist (case '(("(ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"CIRCLE\") (67 . 1) (10 50.0 50.0 0.0) (40 . 10.0)))) (command \"_.MVIEW\" \"_O\" c) " nil)
                  ("(ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (67 . 1) (100 . \"AcDbSpline\") (70 . 8) (71 . 3) (72 . 8) (73 . 4) (74 . 0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 20.0 0.0 0.0) (10 20.0 20.0 0.0) (10 0.0 20.0 0.0)))) (command \"_.MVIEW\" \"_O\" c) " t)
                  ("(ml) (setvar \"TILEMODE\" 0) (command \"_.MVIEW\" \"_R\" \"PAIR\") " t)
                  ("(ml) (setvar \"TILEMODE\" 0) (setq c (entmakex '((0 . \"CIRCLE\") (67 . 1) (10 50.0 50.0 0.0) (40 . 10.0)))) (command \"_.MVIEW\" \"_O\" c) (command \"_.MOVE\" (entlast) \"\" (quote (0.0 0.0)) (quote (1.0 0.0)))" t)))
    (destructuring-bind (source expected) case
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (is (eq expected (and (search "[layout]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ +viewport-helpers+ source))))
                              t))
            "~A: ~A" dialect source)))))

(test a-layout-goes-to-a-file-and-comes-from-it
  ;; probes/sunset/probe-layout-template.lsp: AutoCAD 2022, BricsCAD V27
  (uiop:with-temporary-file (:pathname path :type "dxf")
    (let ((source (format nil "(defun ty (e) (if (and e (entget e)) (cdr (assoc 0 (entget e))))) (defun cl (e) (list (rnd (cdr (sh e))) (gr 90 e) (ty (gr 340 e)) (rnd (gr 17 e)))) (defun al () (mapcar (quote ty) (progn (setq s (ssget \"_X\" (list (cons 410 (getvar \"CTAB\")))) i -1 r nil) (repeat (sslength s) (setq r (cons (ssname s (setq i (1+ i))) r))) r))) (setq f \"~A\") (entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"USED\") (70 . 0) (62 . 3) (6 . \"Continuous\"))) (entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"IDLE\") (70 . 0) (62 . 4) (6 . \"Continuous\"))) (foreach n '(\"BB\" \"IDLE-BLOCK\") (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"USED\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (entmake '((0 . \"ENDBLK\")))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 20.0 10.0 0.0))) (setvar \"TILEMODE\" 0) (entmake '((0 . \"INSERT\") (67 . 1) (2 . \"BB\") (10 5.0 5.0 0.0))) (setq c (entmakex '((0 . \"CIRCLE\") (67 . 1) (8 . \"USED\") (10 50.0 50.0 0.0) (40 . 10.0)))) (command \"_.MVIEW\" \"_O\" c) (command \"_.-LAYOUT\" \"_SA\" \"Layout1\" f) (command \"_.-LAYOUT\" \"_T\" f \"Layout1\") (command \"_.-LAYOUT\" \"_T\" f \"*\") (setq r (list (getvar \"CTAB\") (layoutlist))) (command \"_.-LAYOUT\" \"_S\" (last (layoutlist))) (list r (al) (mapcar (quote (lambda (e) (ty (gr 340 e)))) (vps)))"
                          (uiop:native-namestring path))))
      (loop for (dialect expected) in '((:autocad-2022 "((\"Layout1\" (\"Layout1\" \"Layout2\" \"Layout2-Layout1\" \"Layout3-Layout1\")) (\"VIEWPORT\" \"VIEWPORT\" \"INSERT\" \"CIRCLE\" \"VIEWPORT\") (nil nil \"CIRCLE\"))")
                                        (:bricscad-v27 "((\"Layout1\" (\"Layout1\" \"Layout2\" \"Layout3-Layout1\")) (\"VIEWPORT\" \"VIEWPORT\" \"INSERT\" \"CIRCLE\" \"VIEWPORT\") (NIL NIL \"CIRCLE\"))"))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ +viewport-helpers+ source))
            do (is (string-equal expected got) "FILE ~A gives ~A" dialect got)
               ;; the file has what the layout needs, and nothing else
               (let ((drawing (clautolisp.drawing:read-drawing path)))
                 (flet ((there-p (kind name) (and (clautolisp.drawing:find-table-record drawing kind name) t)))
                   (is (equal '(t nil t nil) (list (there-p :layer "USED") (there-p :layer "IDLE")
                                                   (there-p :block-record "BB") (there-p :block-record "IDLE-BLOCK"))))
                   (is (= 5 (length (clautolisp.drawing:block-entities drawing "*Paper_Space"))))
                   (is (null (clautolisp.drawing:block-entities drawing "*Model_Space")))))))))

(test ssget-gives-no-parts-of-entities
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "(1 nil 1)"
                      (%activex-print dialect "(progn (entmake '((0 . \"POLYLINE\") (66 . 1) (10 0.0 0.0 0.0) (70 . 1))) (foreach p '((0.0 0.0 0.0) (2.0 0.0 0.0) (2.0 4.0 0.0)) (entmake (list '(0 . \"VERTEX\") (cons 10 p)))) (entmake '((0 . \"SEQEND\"))) (list (sslength (ssget \"_X\")) (ssget \"_X\" '((0 . \"VERTEX\"))) (sslength (ssget \"_C\" '(-1.0 -1.0) '(5.0 5.0)))))"))
        "~A" dialect)))

(test quick-dimensions
  ;; probes/sunset/probe-dimension-commands-5.lsp and -6: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; QDIM Continuous, over and beside the entities
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_C\" '(120.0 40.0))) '(10 13 14 50))"
                   "(0 (((120.0 40.0 0.0) (100.0 20.0 0.0) (120.0 25.0 0.0) 0.0) ((150.0 40.0 0.0) (120.0 25.0 0.0) (150.0 10.0 0.0) 0.0) ((170.0 40.0 0.0) (150.0 10.0 0.0) (170.0 20.0 0.0) 0.0) ((200.0 40.0 0.0) (170.0 20.0 0.0) (200.0 0.0 0.0) 0.0) ((205.0 40.0 0.0) (200.0 0.0 0.0) (205.0 20.0 0.0) 0.0)))"
                   "(0 (((120.0 40.0 0.0) (100.0 20.0 0.0) (120.0 25.0 0.0) 0.0) ((150.0 40.0 0.0) (120.0 25.0 0.0) (150.0 10.0 0.0) 0.0) ((170.0 40.0 0.0) (150.0 10.0 0.0) (170.0 20.0 0.0) 0.0) ((200.0 40.0 0.0) (170.0 20.0 0.0) (200.0 0.0 0.0) 0.0) ((205.0 40.0 0.0) (200.0 0.0 0.0) (205.0 20.0 0.0) 0.0)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_C\" '(240.0 10.0))) '(10 13 14 50))"
                   "(0 (((240.0 0.0 0.0) (170.0 -5.0 0.0) (200.0 0.0 0.0) 4.712) ((240.0 10.0 0.0) (200.0 0.0 0.0) (150.0 10.0 0.0) 4.712) ((240.0 20.0 0.0) (150.0 10.0 0.0) (205.0 20.0 0.0) 4.712) ((240.0 25.0 0.0) (205.0 20.0 0.0) (120.0 25.0 0.0) 4.712)))"
                   "(0 (((240.0 0.0 0.0) (170.0 -5.0 0.0) (200.0 0.0 0.0) 1.571) ((240.0 10.0 0.0) (200.0 0.0 0.0) (150.0 10.0 0.0) 1.571) ((240.0 20.0 0.0) (150.0 10.0 0.0) (205.0 20.0 0.0) 1.571) ((240.0 25.0 0.0) (205.0 20.0 0.0) (120.0 25.0 0.0) 1.571)))")
                  ;; Staggered: the innermost at the place on AutoCAD, the outermost on BricsCAD
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_S\" '(120.0 40.0))) '(10 11 13 14))"
                   "(0 (((170.0 40.0 0.0) (160.0 41.901 0.0) (150.0 10.0 0.0) (170.0 20.0 0.0)) ((200.0 43.75 0.0) (194.462 45.651 0.0) (120.0 25.0 0.0) (200.0 0.0 0.0)) ((205.0 47.5 0.0) (106.403 49.401 0.0) (100.0 20.0 0.0) (205.0 20.0 0.0))))"
                   "(0 (((205.0 40.0 0.0) (106.403 41.901 0.0) (100.0 20.0 0.0) (205.0 20.0 0.0)) ((200.0 36.25 0.0) (194.462 38.151 0.0) (120.0 25.0 0.0) (200.0 0.0 0.0)) ((170.0 32.5 0.0) (160.0 34.401 0.0) (150.0 10.0 0.0) (170.0 20.0 0.0))))")
                  ;; Baseline, from the point nearest to the datum point; AutoCAD goes both ways
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_B\" '(120.0 40.0))) '(10 13 14 50))"
                   "(0 (((120.0 40.0 0.0) (100.0 20.0 0.0) (120.0 25.0 0.0) 0.0) ((150.0 43.75 0.0) (100.0 20.0 0.0) (150.0 10.0 0.0) 0.0) ((170.0 47.5 0.0) (100.0 20.0 0.0) (170.0 20.0 0.0) 0.0) ((200.0 51.25 0.0) (100.0 20.0 0.0) (200.0 0.0 0.0) 0.0) ((205.0 55.0 0.0) (100.0 20.0 0.0) (205.0 20.0 0.0) 0.0)))"
                   "(0 (((205.0 40.0 0.0) (100.0 20.0 0.0) (205.0 20.0 0.0) 0.0) ((200.0 36.25 0.0) (100.0 20.0 0.0) (200.0 0.0 0.0) 0.0) ((170.0 32.5 0.0) (100.0 20.0 0.0) (170.0 20.0 0.0) 0.0) ((150.0 28.75 0.0) (100.0 20.0 0.0) (150.0 10.0 0.0) 0.0) ((120.0 25.0 0.0) (100.0 20.0 0.0) (120.0 25.0 0.0) 0.0)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_B\" '(60.0 10.0))) '(10 13 14 50))"
                   "(0 (((60.0 -5.0 0.0) (100.0 0.0 0.0) (170.0 -5.0 0.0) 4.712) ((60.0 10.0 0.0) (100.0 0.0 0.0) (150.0 10.0 0.0) 4.712) ((56.25 20.0 0.0) (100.0 0.0 0.0) (100.0 20.0 0.0) 4.712) ((52.5 25.0 0.0) (100.0 0.0 0.0) (120.0 25.0 0.0) 4.712)))"
                   "(0 (((60.0 25.0 0.0) (170.0 -5.0 0.0) (120.0 25.0 0.0) 1.571) ((63.75 20.0 0.0) (170.0 -5.0 0.0) (100.0 20.0 0.0) 1.571) ((67.5 10.0 0.0) (170.0 -5.0 0.0) (150.0 10.0 0.0) 1.571) ((71.25 0.0 0.0) (170.0 -5.0 0.0) (100.0 0.0 0.0) 1.571)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_P\" '(200.0 0.0) \"_B\" '(120.0 40.0))) '(10 13 14 50))"
                   "(0 (((170.0 40.0 0.0) (200.0 0.0 0.0) (170.0 20.0 0.0) 0.0) ((150.0 43.75 0.0) (200.0 0.0 0.0) (150.0 10.0 0.0) 0.0) ((120.0 47.5 0.0) (200.0 0.0 0.0) (120.0 25.0 0.0) 0.0) ((100.0 51.25 0.0) (200.0 0.0 0.0) (100.0 20.0 0.0) 0.0) ((205.0 40.0 0.0) (200.0 0.0 0.0) (205.0 20.0 0.0) 0.0)))"
                   "(0 (((100.0 40.0 0.0) (200.0 0.0 0.0) (100.0 20.0 0.0) 0.0) ((120.0 36.25 0.0) (200.0 0.0 0.0) (120.0 25.0 0.0) 0.0) ((150.0 32.5 0.0) (200.0 0.0 0.0) (150.0 10.0 0.0) 0.0) ((170.0 28.75 0.0) (200.0 0.0 0.0) (170.0 20.0 0.0) 0.0) ((205.0 25.0 0.0) (200.0 0.0 0.0) (205.0 20.0 0.0) 0.0)))")
                  ;; Ordinate; the kind of the last one is the default
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_O\" '(120.0 40.0))) '(10 11 14 42)) (do (append (list \"_.QDIM\") qs (list \"\" '(120.0 40.0))) '(11 42))"
                   "(0 (((98.099 43.265 0.0) 100.0) ((118.099 43.265 0.0) 120.0) ((148.099 43.265 0.0) 150.0) ((168.099 43.265 0.0) 170.0) ((198.099 43.404 0.0) 200.0) ((203.099 43.417 0.0) 205.0)))"
                   "(0 (((100.0 43.265 0.0) 100.0) ((120.0 43.265 0.0) 120.0) ((150.0 43.265 0.0) 150.0) ((170.0 43.265 0.0) 170.0) ((200.0 43.404 0.0) 200.0) ((205.0 43.417 0.0) 205.0)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_P\" '(200.0 0.0) \"_O\" '(120.0 40.0))) '(10 42))"
                   "(0 (((200.0 0.0 0.0) 100.0) ((200.0 0.0 0.0) 80.0) ((200.0 0.0 0.0) 50.0) ((200.0 0.0 0.0) 30.0) ((200.0 0.0 0.0) 0.0) ((200.0 0.0 0.0) 5.0)))"
                   "(0 (((200.0 0.0 0.0) 0.0) ((200.0 0.0 0.0) 5.0) ((200.0 0.0 0.0) 30.0) ((200.0 0.0 0.0) 50.0) ((200.0 0.0 0.0) 80.0) ((200.0 0.0 0.0) 100.0)))")
                  ;; Radius, Diameter, centers
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (entmakex '((0 . \"CIRCLE\") (10 110.0 -30.0 0.0) (40 . 5.0))) (entmakex '((0 . \"CIRCLE\") (10 140.0 -35.0 0.0) (40 . 8.0))) (entmakex '((0 . \"ARC\") (10 170.0 -30.0 0.0) (40 . 6.0) (50 . 0.0) (51 . 2.0))))) (do (append (list \"_.QDIM\") qs (list \"\" \"_R\" '(116.0 -20.0))) '(10 15 11 70))"
                   "(0 (((110.0 -30.0 0.0) (112.572 -25.713 0.0) (114.882 -18.177 0.0) 36) ((140.0 -35.0 0.0) (144.116 -28.14 0.0) (146.418 -20.608 0.0) 36) ((170.0 -30.0 0.0) (173.242 -24.951 0.0) (175.77 -17.495 0.0) 36)))"
                   "(0 (((110.0 -30.0 0.0) (112.572 -25.713 0.0) (114.882 -18.177 0.0) 36) ((140.0 -35.0 0.0) (144.116 -28.14 0.0) (146.418 -20.608 0.0) 36) ((170.0 -30.0 0.0) (173.242 -24.951 0.0) (175.77 -17.495 0.0) 36)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (entmakex '((0 . \"CIRCLE\") (10 110.0 -30.0 0.0) (40 . 5.0))) (entmakex '((0 . \"CIRCLE\") (10 140.0 -35.0 0.0) (40 . 8.0))) (entmakex '((0 . \"ARC\") (10 170.0 -30.0 0.0) (40 . 6.0) (50 . 0.0) (51 . 2.0))))) (do (append (list \"_.QDIM\") qs (list \"\" \"_C\" '(120.0 -60.0))) '(10 13 14 50))"
                   "(0 (((140.0 -60.0 0.0) (110.0 -30.0 0.0) (140.0 -35.0 0.0) 0.0) ((170.0 -60.0 0.0) (140.0 -35.0 0.0) (170.0 -30.0 0.0) 0.0)))"
                   "(0 (((140.0 -60.0 0.0) (110.0 -30.0 0.0) (140.0 -35.0 0.0) 0.0) ((170.0 -60.0 0.0) (140.0 -35.0 0.0) (170.0 -30.0 0.0) 0.0)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (entmakex '((0 . \"CIRCLE\") (10 110.0 -30.0 0.0) (40 . 5.0))) (entmakex '((0 . \"CIRCLE\") (10 140.0 -35.0 0.0) (40 . 8.0))) (entmakex '((0 . \"ARC\") (10 170.0 -30.0 0.0) (40 . 6.0) (50 . 0.0) (51 . 2.0))))) (do (append (list \"_.QDIM\") qs (list \"\" \"_D\" '(116.0 -20.0))) '(10 15 70))"
                   "(0 (((107.428 -34.287 0.0) (112.572 -25.713 0.0) 163) ((135.884 -41.86 0.0) (144.116 -28.14 0.0) 163) ((166.758 -35.049 0.0) (173.242 -24.951 0.0) 163)))"
                   "(0 (((107.428 -34.287 0.0) (112.572 -25.713 0.0) 35) ((135.884 -41.86 0.0) (144.116 -28.14 0.0) 35) ((166.758 -35.049 0.0) (173.242 -24.951 0.0) 35)))")
                  ;; polylines; nothing to measure
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq pl (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 40.0 0.0) (42 . 0.5) (10 40.0 20.0)))) (setq qs (list pl)) (list (do (append (list \"_.QDIM\") qs (list \"\" \"_C\" '(20.0 40.0))) '(10 13 14 50)) (do (append (list \"_.QDIM\") qs (list \"\" \"_R\" '(70.0 10.0))) '(10 15)))"
                   "((0 (((40.0 40.0 0.0) (0.0 0.0 0.0) (40.0 20.0 0.0) 0.0))) (0 (((32.5 10.0 0.0) (45.0 10.0 0.0)))))"
                   "((0 (((40.0 40.0 0.0) (0.0 0.0 0.0) (40.0 20.0 0.0) 0.0))) (0 (((32.5 10.0 0.0) (45.0 10.0 0.0)))))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"no\")))) e0 (entlast)) (command \"_.QDIM\" (car qs) \"\") (list (act) (nw '(0)))"
                   "(0 nil)"
                   "(0 NIL)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test leaders-with-other-annotations
  ;; probes/sunset/probe-dimension-commands-5.lsp and -6: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; a block; a copy of a text, of a block, of a circle
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq r (list (do '(\"_.LEADER\" (0.0 0.0) (-5.0 5.0) \"_A\" \"\" \"_B\" \"PB\" (-9.0 5.0) 1.0 1.0 0.0) '(0 10 340 71 72 73 74 212 213)))) (setq i (entlast)) (reverse (cons (do (list \"_.LEADER\" (quote (0.0 0.0)) (quote (5.0 5.0)) (quote (9.0 5.0)) \"\" \"\" \"_C\" i) '(0 10 340 71 72 73 74 212 213)) r))"
                   "((0 ((\"LEADER\" (0.0 0.0 0.0) \"INSERT\" 1 0 2 1 (4.0 0.0 0.0) (0.0 0.0 0.0)) (\"INSERT\" (-9.0 5.0 0.0) nil 0 nil nil nil nil nil))) (0 ((\"LEADER\" (0.0 0.0 0.0) \"INSERT\" 1 0 2 0 (0.0 0.0 0.0) (0.0 0.0 0.0)) (\"INSERT\" (9.0 5.0 0.0) nil 0 nil nil nil nil nil))))"
                   "((0 ((\"LEADER\" (0.0 0.0 0.0) \"INSERT\" 1 0 2 0 (4.0 0.0 0.0) (0.0 0.0 0.0)) (\"INSERT\" (-9.0 5.0 0.0) NIL 0 NIL NIL NIL NIL NIL))) (0 ((\"LEADER\" (0.0 0.0 0.0) \"INSERT\" 1 0 2 1 (0.0 0.0 0.0) (0.0 0.0 0.0)) (\"INSERT\" (9.0 5.0 0.0) NIL 0 NIL NIL NIL NIL NIL))))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq x (entmakex '((0 . \"TEXT\") (10 50.0 50.0 0.0) (40 . 2.5) (1 . \"copied\")))) (do (list \"_.LEADER\" '(0.0 0.0) '(5.0 5.0) '(9.0 5.0) \"\" \"\" \"_C\" x) '(0 10 340 71 72 73 74 212 213))"
                   "(0 ((\"LEADER\" (0.0 0.0 0.0) \"MTEXT\" 1 0 0 0 (0.0 0.0 0.0) (0.0 0.0 0.0)) (\"MTEXT\" (9.625 5.625 0.0) nil 4 5 1 nil nil nil)))"
                   "(0 ((\"LEADER\" (0.0 0.0 0.0) \"MTEXT\" 1 0 0 0 (0.0 0.0 0.0) (0.0 0.0 0.0)) (\"MTEXT\" (9.625 5.625 0.0) NIL 7 1 1 NIL NIL NIL)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq x (entmakex '((0 . \"CIRCLE\") (10 50.0 50.0 0.0) (40 . 2.5)))) (do (list \"_.LEADER\" '(0.0 0.0) '(5.0 5.0) '(9.0 5.0) \"\" \"\" \"_C\" x) '(0 73 74))"
                   "(1 ((\"LEADER\" 3 1)))"
                   "(1 ((\"LEADER\" 3 1)))")
                  ;; QLEADER: three points, a width, the lines
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (do '(\"_.QLEADER\" (0.0 0.0) (5.0 5.0) (9.0 5.0) 0.0 \"words\" \"\") '(0 10 340 71 72 73 74 212 213))"
                   "(0 ((\"LEADER\" (0.0 0.0 0.0) \"MTEXT\" 1 0 0 0 (0.0 0.0 0.0) (0.0 -1.25 0.0)) (\"MTEXT\" (9.625 6.25 0.0) nil 1 1 1 nil nil nil)))"
                   "(0 ((\"LEADER\" (0.0 0.0 0.0) \"MTEXT\" 1 0 0 0 (0.0 0.0 0.0) (0.0 -1.25 0.0)) (\"MTEXT\" (9.625 6.25 0.0) NIL 1 1 1 NIL NIL NIL)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (do '(\"_.QLEADER\" (0.0 0.0) (-5.0 5.0) \"\" 20.0 \"one\" \"two\" \"\") '(0 1 10 41 71 213))"
                   "(0 ((\"LEADER\" nil (0.0 0.0 0.0) 5.566 1 (0.0 1.25 0.0)) (\"MTEXT\" \"one\\\\Ptwo\" (-5.625 3.75 0.0) 20.0 9 nil)))"
                   "(0 ((\"LEADER\" NIL (0.0 0.0 0.0) 5.566 1 (0.0 1.25 0.0)) (\"MTEXT\" \"one\\\\Ptwo\" (-5.625 3.75 0.0) 20.0 9 NIL)))")
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (do '(\"_.QLEADER\" (0.0 0.0) (5.0 5.0) \"\" \"\" \"words\" \"\") '(0 1 10 41 71))"
                   "(0 ((\"LEADER\" nil (0.0 0.0 0.0) 9.171 1) (\"MTEXT\" \"words\" (5.625 6.25 0.0) 0.0 1)))"
                   "(0 ((\"LEADER\" NIL (0.0 0.0 0.0) 9.171 1) (\"MTEXT\" \"words\" (5.625 6.25 0.0) 0.0 1)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test turned-texts-of-dimensions
  ;; probes/sunset/probe-dimension-commands-3.lsp, -5 and -6: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; in a line with room; to a side; oblique
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (command \"_.DIMLINEAR\" (quote (0.0 0.0)) (quote (40.0 0.0)) (quote (20.0 8.0))) (setq d (entlast)) (list (progn (command \"_.DIMTEDIT\" d \"_A\" 90.0) (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d '(30.0 8.0)) (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d \"_L\") (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d \"_R\") (gs d '(11 53 70))) (progn (command \"_.DIMEDIT\" \"_R\" 60.0 d \"\") (gs d '(11 53 70))) (progn (command \"_.DIMEDIT\" \"_O\" d \"\" 60.0) (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d '(10.0 14.0)) (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d \"_H\") (gs d '(11 53 70))))"
                   "(((20.0 8.0 0.0) 1.571 32) ((30.0 8.0 0.0) 1.571 160) ((5.026 8.0 0.0) 1.571 32) ((34.974 8.0 0.0) 1.571 32) ((34.679 8.0 0.0) 1.047 32) ((39.298 8.0 0.0) 1.047 32) ((10.0 14.0 0.0) 1.047 160) ((42.496 15.901 0.0) 0.0 32))"
                   "(((20.0 8.0 0.0) 1.571 32) ((30.0 8.0 0.0) 1.571 160) ((5.026 8.0 0.0) 1.571 32) ((34.974 8.0 0.0) 1.571 32) ((34.679 8.0 0.0) 1.047 32) ((39.298 8.0 0.0) 1.047 32) ((10.0 14.0 0.0) 1.047 160) ((42.496 15.901 0.0) 0.0 32))")
                  ;; without room; at the left side when DIMJUST is 1
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (command \"_.DIMLINEAR\" (quote (0.0 0.0)) (quote (10.0 0.0)) (quote (5.0 8.0))) (setq d (entlast)) (list (progn (command \"_.DIMTEDIT\" d \"_R\") (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d \"_L\") (gs d '(11 53 70))) (progn (command \"_.DIMTEDIT\" d \"_A\" 30.0) (gs d '(11 53 70))))"
                   "(((5.0 9.901 0.0) 0.0 32) ((5.0 9.901 0.0) 0.0 32) ((-5.148 8.0 0.0) 0.524 32))"
                   "(((4.581 9.901 0.0) 0.0 32) ((5.419 9.901 0.0) 0.0 32) ((-5.148 8.0 0.0) 0.524 32))")
                  ;; a radius, an angle
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (do '(\"_.CIRCLE\" (30.0 0.0) 5.0) '(0)) (setq c (entlast)) (list (do (list \"_.DIMRADIUS\" (list c '(35.0 0.0 0.0)) \"_A\" 30.0 '(45.0 8.0)) '(11 15 53 70)) (do (list \"_.DIMRADIUS\" (list c '(35.0 0.0 0.0)) \"_A\" 30.0 '(45.0 -2.0)) '(11 53)))"
                   "((0 (((50.15 8.0 0.0) (34.412 2.353 0.0) 0.524 164))) (0 (((50.15 -2.0 0.0) 0.524))))"
                   "((0 (((47.65 8.0 0.0) (34.412 2.353 0.0) 0.524 164))) (0 (((47.65 -2.0 0.0) 0.524))))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test dimensions-of-a-segment-of-a-polyline
  ;; probes/sunset/probe-dimension-commands-6.lsp: AutoCAD 2022 asks again, BricsCAD takes the arc
  (dolist (case '(
                  ;; DIMLINEAR, DIMRADIUS, DIMARC; DIMREGEN does nothing
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq pl (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 40.0 0.0) (42 . 0.5) (10 40.0 20.0)))) (list (do (list \"_.DIMLINEAR\" \"\" (list pl '(20.0 0.0 0.0))) '(0)) (do (list \"_.DIMRADIUS\" (list pl '(48.0 5.0 0.0)) '(60.0 10.0)) '(10 15 11 42 70)) (do (list \"_.DIMARC\" (list pl '(48.0 5.0 0.0))) '(0)) (do '(\"_.DIMREGEN\") '(0)))"
                   "((1 nil) (1 nil) (1 nil) (0 nil))"
                   "((0 NIL) (0 (((32.5 10.0 0.0) (45.0 10.0 0.0) (60.0 10.0 0.0) 12.5 164))) (1 NIL) (0 NIL))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test dimensions-the-products-make-differently-warn
  (dolist (case '(("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_C\" '(120.0 40.0))) '(10 13 14 50))" nil)
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq qs (list (ln 100.0 0.0 100.0 20.0) (ln 120.0 0.0 120.0 25.0) (ln 150.0 0.0 150.0 10.0) (ln 170.0 -5.0 170.0 20.0) (ln 200.0 0.0 205.0 20.0))) (do (append (list \"_.QDIM\") qs (list \"\" \"_B\" '(120.0 40.0))) '(10 13 14 50))" t)
                  ("(setvar \"CMDECHO\" 0) (foreach v '((\"DIMTXT\" . 2.5) (\"DIMASZ\" . 2.5) (\"DIMGAP\" . 0.625) (\"DIMEXO\" . 0.625) (\"DIMEXE\" . 1.25) (\"DIMDLI\" . 3.75) (\"DIMTAD\" . 1) (\"DIMTIH\" . 0) (\"DIMTOH\" . 0) (\"DIMTOFL\" . 1) (\"DIMTIX\" . 0) (\"DIMCEN\" . 2.5) (\"DIMDEC\" . 2) (\"DIMZIN\" . 8)) (setvar (car v) (cdr v))) (setvar \"TEXTSTYLE\" \"Standard\") (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((= (type x) 'ENAME) (cdr (assoc 0 (entget x)))) ((atom x) x) (t (cons (rd (car x)) (rd (cdr x)))))) (defun gs (e l) (mapcar '(lambda (c) (rd (cdr (assoc c (entget e))))) l)) (defun nw (l / e r) (setq e (if e0 (entnext e0) (entnext))) (while e (setq r (cons (gs e l) r) e (entnext e))) (reverse r)) (defun act () (logand 1 (getvar \"CMDACTIVE\"))) (defun do (x l / a) (setq e0 (entlast)) (apply 'command x) (setq a (act)) (if (= a 1) (command)) (list a (nw l))) (defun ln (x1 y1 x2 y2) (entmakex (list '(0 . \"LINE\") (list 10 x1 y1 0.0) (list 11 x2 y2 0.0)))) (setq pl (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 40.0 0.0) (42 . 0.5) (10 40.0 20.0)))) (do (list \"_.DIMLINEAR\" \"\" (list pl '(20.0 0.0 0.0))) '(0))" t)))
    (destructuring-bind (source expected) case
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (is (eq expected (and (search "[edit-option]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ source)))) t))
            "~A: ~A" dialect source)))))

(test options-of-a-selection
  ;; probes/sunset/probe-more-commands.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; windows, polygons, a fence, All, Last
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_W\" '(-1.0 -0.5) '(11.0 1.5) \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_BOX\" '(6.0 -0.5) '(4.0 1.5) \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_BOX\" '(4.0 -0.5) '(6.0 1.5) \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_WP\" '(-1.0 -0.5) '(11.0 -0.5) '(11.0 2.5) '(-1.0 2.5) \"\" \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_CP\" '(4.0 -0.5) '(6.0 -0.5) '(6.0 1.5) '(4.0 1.5) \"\" \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_F\" '(5.0 -0.5) '(5.0 1.5) \"\" \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_ALL\" \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_L\" \"\") (ys (ssget \"_P\"))))"
                   "((1.0 0.0) (1.0 0.0 0.0) (5.0) (2.0 1.0 0.0 2.0) (1.0 0.0 0.0) (1.0 0.0) (5.0 2.0 1.0 0.0 2.0 2.0 2.0 2.0 0.0 2.0 2.0 0.0) (5.0))"
                   "((1.0 0.0) (1.0 0.0 0.0) (5.0) (2.0 1.0 0.0 2.0) (1.0 0.0 0.0) (1.0 0.0) (0.0 2.0 2.0 0.0 2.0 2.0 2.0 2.0 0.0 1.0 2.0 5.0) (5.0))")
                  ;; Undo, Remove, Add, Single, AUto, Multiple, Previous
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" a b \"_U\" \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" a b \"_R\" a \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" a \"_R\" a \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_ALL\" \"_R\" a \"_A\" a \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_SI\" \"_C\" '(4.0 -0.5) '(6.0 1.5)) (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" \"_AU\" '(5.0 1.0) \"\") (ys (ssget \"_P\"))))"
                   "((0.0) (1.0) (5.0) (5.0 2.0 1.0 2.0 2.0 2.0 2.0 0.0 2.0 2.0 0.0 0.0) (1.0 0.0 0.0) (1.0))"
                   "((0.0) (1.0) (5.0) (0.0 2.0 2.0 0.0 2.0 2.0 2.0 2.0 1.0 2.0 5.0 0.0) (1.0 0.0 0.0) (1.0))")
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (progn (command \"_.SELECT\" a b \"\") (command \"_.MOVE\" \"_P\" \"\" '(0.0 0.0) '(0.0 0.0)) (list (ys (ssget \"_P\")) (progn (command \"_.SELECT\" \"_P\" \"_R\" a \"\") (ys (ssget \"_P\")))))"
                   "((0.0 1.0) (1.0))"
                   "((0.0 1.0) (1.0))")
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (progn (command \"_.SELECT\" \"_M\" '(5.0 1.0) '(5.0 2.0) \"\") (setq n (getvar \"CMDACTIVE\")) (command) (list n (ys (ssget \"_P\"))))"
                   "(1 (1.0 2.0))"
                   "(0 (1.0 2.0))")
                  ;; a point on nothing
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" '(6.0 -0.5) '(4.0 1.5) \"\") (ys (ssget \"_P\"))) (progn (command \"_.SELECT\" z \"\") (command \"_.SELECT\" '(-1.0 -0.5) '(5.0 1.0) \"\" ) (ys (ssget \"_P\"))))"
                   "((0.0) (1.0))"
                   "((1.0 0.0 0.0) (5.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test oops-and-redo
  ;; probes/sunset/probe-more-commands.lsp, -2.lsp and -3.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; OOPS: the last ERASE, -BLOCK
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (do (list \"_.ERASE\" a b \"\") '(al (list a b))) (do '(\"_.OOPS\") '(al (list a b))) (do '(\"_.OOPS\") '(al (list a b))) (progn (entdel c) (do '(\"_.OOPS\") '(al (list a b c)))))"
                   "((nil nil) (T T) (T T) (T T nil))"
                   "((NIL NIL) (T T) (T T) (T T NIL))")
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (do (list \"_.-BLOCK\" \"BQ\" '(0.0 0.0) a b \"\") '(al (list a b))) (do '(\"_.OOPS\") '(al (list a b))))"
                   "((nil nil) (T T))"
                   "((NIL NIL) (T T))")
                  ;; REDO: one undo command or one step; not after a change
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (progn (defun m (e) (command \"_.MOVE\" e \"\" '(0.0 0.0) '(0.0 20.0))) (defun ab () (mapcar '(lambda (e) (caddr (assoc 10 (entget e)))) (list a b))) (m a) (m b) (list (do '(\"_.UNDO\" 2) '(ab)) (do '(\"_.REDO\") '(ab)) (do '(\"_.U\") '(ab)) (do '(\"_.REDO\") '(ab)) (do '(\"_.REDO\") '(ab)) (progn (command \"_.U\") (setvar \"LTSCALE\" 2.0) (command \"_.REDO\") (ab))))"
                   "((0.0 1.0) (20.0 21.0) (20.0 1.0) (20.0 21.0) (20.0 21.0) (20.0 1.0))"
                   "((0.0 1.0) (20.0 1.0) (0.0 1.0) (20.0 1.0) (20.0 21.0) (20.0 1.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test commands-of-layers
  ;; probes/sunset/probe-more-commands.lsp and -3.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; LAYOFF, LAYON, LAYFRZ, LAYTHW, LAYLCK, LAYULK, LAYMCUR, LAYCUR
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (do (list \"_.LAYOFF\" (pk a) (pk b) \"_U\" \"\") (quote (lay))) (do (list \"_.LAYON\") (quote (lay))) (do (list \"_.LAYOFF\" (pk z) \"_N\" \"\") (quote (lay))) (do (list \"_.LAYOFF\" (pk z) \"_Y\" \"\") (quote (lay))) (do (list \"_.LAYON\") (quote (lay))))"
                   "((\"0\" (7 0) (-7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (-7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)))"
                   "((\"0\" (7 0) (-7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (-7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)))")
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (do (list \"_.LAYFRZ\" (pk a) (pk b) (pk z) \"\") (quote (lay))) (do (list \"_.LAYTHW\") (quote (lay))) (do (list \"_.LAYLCK\" a) (quote (lay))) (do (list \"_.LAYULK\" a) (quote (lay))) (do (list \"_.LAYMCUR\" b) (quote (lay))) (do (list \"_.LAYCUR\" a z \"\") (quote (mapcar '(lambda (e) (cdr (assoc 8 (entget e)))) (list a z)))))"
                   "((\"0\" (7 0) (7 1) (7 1) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 4) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"LB\" (7 0) (7 0) (7 0) (7 0)) (\"LB\" \"LB\"))"
                   "((\"0\" (7 0) (7 1) (7 1) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 4) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"LB\" (7 0) (7 0) (7 0) (7 0)) (\"LB\" \"LB\"))")
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (do (list \"_.LAYOFF\" a \"\") '(lay))"
                   "(\"0\" (7 0) (7 0) (7 0) (7 0))"
                   "(\"0\" (7 0) (-7 0) (7 0) (7 0))")
                  ;; LAYISO, LAYUNISO
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (do (list \"_.LAYISO\" a b \"\") (quote (lay))) (do (list \"_.LAYUNISO\") (quote (lay))) (do (list \"_.LAYUNISO\") (quote (lay))) (do (list \"_.LAYISO\" z b \"\") (quote (lay))) (do (list \"_.LAYUNISO\") (quote (lay))))"
                   "((\"LA\" (7 4) (7 0) (7 0) (7 4)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 4) (7 0) (7 4)) (\"0\" (7 0) (7 0) (7 0) (7 0)))"
                   "((\"LA\" (7 4) (7 0) (7 0) (7 4)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 0) (7 0) (7 0)) (\"0\" (7 0) (7 4) (7 0) (7 4)) (\"0\" (7 0) (7 0) (7 0) (7 0)))")
                  ;; -LAYMRG and -LAYDEL are AutoCAD's
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (list (do (list \"_.-LAYMRG\" \"_N\" \"LB\" \"\" \"_N\" \"LA\" \"_Y\") (quote (list (lay) (cdr (assoc 8 (entget b)))))) (do (list \"_.-LAYDEL\" \"_N\" \"LC\" \"\" \"_N\") (quote (lay))) (do (list \"_.-LAYDEL\" (pk c) \"\" \"_Y\") (quote (list (lay) (al (list a b c))))) (do (list \"_.-LAYDEL\" \"_N\" \"0\" \"\" \"_Y\") (quote (lay))))"
                   "(((\"0\" (7 0) (7 0) nil (7 0)) \"LA\") (\"0\" (7 0) (7 0) nil (7 0)) ((\"0\" (7 0) (7 0) nil nil) (T T nil)) (\"0\" (7 0) (7 0) nil nil))"
                   "(((\"0\" (7 0) (7 0) (7 0) (7 0)) \"LB\") (\"0\" (7 0) (7 0) (7 0) (7 0)) ((\"0\" (7 0) (7 0) (7 0) (7 0)) (T T T)) (\"0\" (7 0) (7 0) (7 0) (7 0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test texts-attributes-and-files-of-blocks
  ;; probes/sunset/probe-more-commands.lsp and -3.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; SCALETEXT and JUSTIFYTEXT are AutoCAD's
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (setq t1 (entmakex '((0 . \"TEXT\") (10 20.0 0.0 0.0) (40 . 2.0) (1 . \"abc\"))) t2 (entmakex '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 20.0 10.0 0.0) (40 . 2.0) (71 . 1) (1 . \"abc\")))) (defun tx () (mapcar '(lambda (e) (mapcar '(lambda (g) (rd (cdr (assoc g (entget e))))) '(10 40 11 71 72 73))) (list t1 t2))) (list (do (list \"_.SCALETEXT\" t1 t2 \"\" \"_E\" 3.0) (quote (tx))) (do (list \"_.SCALETEXT\" t1 t2 \"\" \"_MC\" \"_S\" 2.0) (quote (tx))) (do (list \"_.JUSTIFYTEXT\" t1 t2 \"\" \"_BR\") (quote (tx))) (do (list \"_.JUSTIFYTEXT\" t1 t2 \"\" \"_L\") (quote (tx))))"
                   "((((20.0 0.0 0.0) 3.0 (0.0 0.0 0.0) 0 0 0) ((20.0 10.0 0.0) 3.0 (1.0 0.0 0.0) 1 5 1)) (((16.621 -1.5 0.0) 6.0 (0.0 0.0 0.0) 0 0 0) ((16.717 11.525 0.0) 6.0 (1.0 0.0 0.0) 1 5 1)) (((16.621 -1.5 0.0) 6.0 (30.136 -3.276 0.0) 0 2 1) ((29.85 5.426 0.0) 6.0 (1.0 0.0 0.0) 9 5 1)) (((16.621 -1.5 0.0) 6.0 (0.0 0.0 0.0) 0 0 0) ((16.717 5.426 0.0) 6.0 (1.0 0.0 0.0) 7 5 1)))"
                   "((((20.0 0.0 0.0) 2.0 (0.0 0.0 0.0) 0 0 0) ((20.0 10.0 0.0) 2.0 (1.0 0.0 0.0) 1 1 1)) (((20.0 0.0 0.0) 2.0 (0.0 0.0 0.0) 0 0 0) ((20.0 10.0 0.0) 2.0 (1.0 0.0 0.0) 1 1 1)) (((20.0 0.0 0.0) 2.0 (0.0 0.0 0.0) 0 0 0) ((20.0 10.0 0.0) 2.0 (1.0 0.0 0.0) 1 1 1)) (((20.0 0.0 0.0) 2.0 (0.0 0.0 0.0) 0 0 0) ((20.0 10.0 0.0) 2.0 (1.0 0.0 0.0) 1 1 1)))")
                  ;; ATTSYNC
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (entmake '((0 . \"BLOCK\") (2 . \"BA\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"ATTDEF\") (10 0.0 2.0 0.0) (40 . 1.0) (1 . \"da\") (2 . \"TA\") (3 . \"pa\") (70 . 0))) (entmake '((0 . \"ATTDEF\") (10 0.0 4.0 0.0) (40 . 1.5) (1 . \"db\") (2 . \"TB\") (3 . \"pb\") (70 . 0))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"INSERT\") (66 . 1) (2 . \"BA\") (10 30.0 0.0 0.0) (41 . 2.0) (42 . 2.0) (43 . 2.0))) (entmake '((0 . \"ATTRIB\") (10 31.0 1.0 0.0) (40 . 1.0) (1 . \"va\") (2 . \"TA\") (70 . 0))) (entmake '((0 . \"ATTRIB\") (10 31.0 3.0 0.0) (40 . 1.0) (1 . \"vc\") (2 . \"TC\") (70 . 0))) (entmake '((0 . \"SEQEND\"))) (setq in (entlast)) (defun at (/ e r) (setq e (entnext in)) (while (= \"ATTRIB\" (cdr (assoc 0 (entget e)))) (setq r (cons (mapcar '(lambda (g) (rd (cdr (assoc g (entget e))))) '(2 1 10 40)) r) e (entnext e))) (list (cdr (assoc 0 (entget e))) (reverse r))) (list (do (list \"_.ATTSYNC\" \"_N\" \"NONE\") (quote (at))) (do (list \"_.ATTSYNC\" \"_N\" \"BA\") (quote (at))))"
                   "((\"SEQEND\" ((\"TA\" \"va\" (31.0 1.0 0.0) 1.0) (\"TC\" \"vc\" (31.0 3.0 0.0) 1.0))) (\"SEQEND\" ((\"TA\" \"va\" (30.0 4.0 0.0) 2.0) (\"TB\" \"db\" (30.0 8.0 0.0) 3.0))))"
                   "((\"SEQEND\" ((\"TA\" \"va\" (31.0 1.0 0.0) 1.0) (\"TC\" \"vc\" (31.0 3.0 0.0) 1.0))) (\"SEQEND\" ((\"TA\" \"va\" (30.0 4.0 0.0) 2.0) (\"TB\" \"db\" (30.0 8.0 0.0) 3.0))))")
                  ;; -WBLOCK: objects, a block, the whole drawing
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (setq f (vl-filename-mktemp \"mcw\" nil \".dxf\")) (defun fi (f / n e r) (setq n (vl-filename-base f)) (command \"_.-INSERT\" (strcat n \"=\" f)) (command) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 10)) r) e (entnext e))) (vl-file-delete f) (reverse r)) (list (do (list \"_.-WBLOCK\" f \"\" '(1.0 1.0) a z \"\") '(list (al (list a z)) (fi f))) (do '(\"_.OOPS\") '(al (list a z))))"
                   "(((nil nil) ((\"LINE\" \"LA\" (-1.0 -1.0 0.0)) (\"LINE\" \"0\" (4.0 4.0 0.0)))) (T T))"
                   "(((NIL NIL) ((\"LINE\" \"LA\" (-1.0 -1.0 0.0)) (\"LINE\" \"0\" (4.0 4.0 0.0)))) (T T))")
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (setq f (vl-filename-mktemp \"mcw\" nil \".dxf\")) (defun fi (f / n e r) (setq n (vl-filename-base f)) (command \"_.-INSERT\" (strcat n \"=\" f)) (command) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 10)) r) e (entnext e))) (vl-file-delete f) (reverse r)) (progn (entmake '((0 . \"BLOCK\") (2 . \"BB\") (70 . 0) (10 1.0 1.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LA\") (10 1.0 1.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (list (do (list \"_.-WBLOCK\" f \"NONE\" \"BB\") '(fi f)) (do (list \"_.-WBLOCK\" f \"*\") '(length (fi f)))))"
                   "(((\"CIRCLE\" \"LA\" (0.0 0.0 0.0))) 12)"
                   "(((\"CIRCLE\" \"LA\" (0.0 0.0 0.0))) 12)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test more-settings
  ;; probes/sunset/probe-more-commands.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; FILL, QTEXT, REGENAUTO, UCSICON
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (mapcar '(lambda (x) (command (car x) (cadr x)) (getvar (caddr x))) '((\"_.FILL\" \"_OFF\" \"FILLMODE\") (\"_.FILL\" \"_ON\" \"FILLMODE\") (\"_.QTEXT\" \"_ON\" \"QTEXTMODE\") (\"_.REGENAUTO\" \"_OFF\" \"REGENMODE\") (\"_.UCSICON\" \"_OFF\" \"UCSICON\") (\"_.UCSICON\" \"_ON\" \"UCSICON\") (\"_.UCSICON\" \"_N\" \"UCSICON\") (\"_.UCSICON\" \"_OR\" \"UCSICON\")))"
                   "(0 1 1 0 2 3 1 3)"
                   "(0 1 1 0 2 3 1 3)")
                  ;; -UNITS; DELAY and AUDIT
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (defun un () (mapcar 'getvar '(\"LUNITS\" \"LUPREC\" \"AUNITS\" \"AUPREC\" \"ANGBASE\" \"ANGDIR\"))) (list (do '(\"_.-UNITS\" 4 3 2 4 \"0\" \"_N\" \"_N\") '(un)) (do '(\"_.-UNITS\" 1 2 3 1 \"\" \"_Y\") '(un)) (do '(\"_.-UNITS\" 2 4 1 0 0 \"_N\") '(un)) (do '(\"_.-UNITS\" \"\" \"\" \"\" \"\" \"\" \"\") '(un)) (do '(\"_.DELAY\" 10) '(getvar \"CMDACTIVE\")) (do '(\"_.AUDIT\" \"_N\") '(getvar \"CMDACTIVE\")))"
                   "((4 1 3 0 1.5708 0) (1 2 2 1 1.5708 1) (2 4 0 0 0.0 0) (2 4 0 0 0.0 0) 0 0)"
                   "((4 1 3 0 1.5707963267949 0) (1 2 2 1 1.5707963267949 1) (2 4 0 0 0.0 0) (2 4 0 0 0.0 0) 0 0)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test selections-and-layer-commands-that-differ-warn
  (dolist (case '(("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (command \"_.LAYOFF\" (pk a) \"\")" nil)
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (command \"_.LAYOFF\" a \"\")" t)
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (command \"_.-LAYDEL\" (pk c) \"\" \"_Y\")" t)
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (command \"_.SELECT\" \"_W\" '(-1.0 -0.5) '(11.0 1.5) \"\")" nil)
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (command \"_.SELECT\" \"_ALL\" \"\")" t)
                  ("(setvar \"CMDECHO\" 0) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (foreach n '(\"LA\" \"LB\" \"LC\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun ys (s / i r) (setq i -1) (if s (repeat (sslength s) (setq r (cons (caddr (assoc 10 (entget (ssname s (setq i (1+ i)))))) r)))) (reverse r)) (defun pk (e) (list e (cdr (assoc 10 (entget e))))) (defun lay () (cons (getvar \"CLAYER\") (mapcar '(lambda (n) (setq n (tblsearch \"LAYER\" n)) (if n (list (cdr (assoc 62 n)) (cdr (assoc 70 n))))) '(\"0\" \"LA\" \"LB\" \"LC\")))) (defun al (l) (mapcar '(lambda (e) (if (entget e) T)) l)) (setq a (ln \"LA\" 0.0) b (ln \"LB\" 1.0) c (ln \"LC\" 2.0) z (entmakex '((0 . \"LINE\") (8 . \"0\") (10 5.0 5.0 0.0) (11 5.0 6.0 0.0)))) (defun do (toks show) (command) (apply 'command toks) (eval show)) (defun rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0)) ((atom x) x) (T (cons (rd (car x)) (rd (cdr x)))))) (command \"_.SELECT\" '(6.0 -0.5) '(4.0 1.5) \"\")" t)))
    (destructuring-bind (source expected) case
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (is (eq expected (and (search "[edit-option]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ source)))) t))
            "~A: ~A" dialect source)))))

(test external-references-by-command
  ;; probes/sunset/probe-xref-command.lsp, -2.lsp and -4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; Attach, Unload, Reload, Detach
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (do (list \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) '(rf)) (do (list \"_.-XREF\" \"_U\" nm) (quote (rf))) (do (list \"_.-XREF\" \"_R\" nm) (quote (rf))) (do (list \"_.-XREF\" \"_D\" nm) (quote (rf))))))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 4)) ((\"X|LX\" 16)) ((\"ENDBLK\" \"0\" nil)) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (nil nil nil 1))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 4)) ((\"X|LX\" 48)) ((\"ENDBLK\" \"0\" NIL)) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (NIL NIL NIL 1))")
                  ;; Overlay, Bind
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (do (list \"_.-XREF\" \"_O\" f '(1.0 2.0) 2.0 \"\" 90.0) '(rf)) (do (list \"_.-XREF\" \"_B\" nm) (quote (rf))))))"
                   "((((\"X\" 44) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 0) (\"X$0$BI\" 0)) ((\"X$0$LX\" 0)) ((\"LINE\" \"X$0$LX\" nil) (\"INSERT\" \"0\" \"X$0$BI\")) 2))"
                   "((((\"X\" 44) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 0) (\"X$0$BI\" 32)) ((\"X$0$LX\" 32)) ((\"LINE\" \"X$0$LX\" NIL) (\"INSERT\" \"0\" \"X$0$BI\")) 2))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (setvar \"BINDTYPE\" 1) (do (list \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) '(rf)) (do (list \"_.-XREF\" \"_B\" nm) (quote (rf))) (setvar \"BINDTYPE\" 0))))"
                   "(1 (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 0)) nil ((\"LINE\" \"LX\" nil) (\"INSERT\" \"0\" \"BI\")) 2) 0)"
                   "(1 (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 0)) NIL ((\"LINE\" \"LX\" NIL) (\"INSERT\" \"0\" \"BI\")) 2) 0)")
                  ;; the colour of a layer stays; -LAYER Set of it is refused
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (do (list \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) '(rf)) (do (list \"_.-LAYER\" \"_C\" 5 (strcat nm \"|LX\") \"\") '(rf)) (do (list \"_.-XREF\" \"_R\" \"*\") (quote (rf))) (cdr (assoc 62 (tblsearch \"LAYER\" (strcat nm \"|LX\")))) (do (list \"_.-LAYER\" \"_S\" (strcat nm \"|LX\")) '(getvar \"CLAYER\")))))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) 5 \"0\")"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) 5 \"0\")")
                  ;; Attach of the name of a reference, of a file that is not there; Reload without the file
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (do (list \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) '(rf)) (do (list \"_.-XREF\" \"_A\" nm '(0.0 9.0) 1.0 1.0 0.0) '(rf)))))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 3))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (do (list \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) '(rf)) (progn (vl-file-delete f) nil) (do (list \"_.-XREF\" \"_R\" nm) (quote (rf))) (do (list \"_.-XREF\" \"_D\" nm) (quote (rf))))))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) nil (((\"X\" 4)) ((\"X|LX\" 16)) ((\"ENDBLK\" \"0\" nil)) 2) (nil nil nil 1))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) NIL (((\"X\" 4)) ((\"X|LX\" 48)) ((\"ENDBLK\" \"0\" NIL)) 2) (NIL NIL NIL 1))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (do (list \"_.-XREF\" \"_A\" f) '(rf))"
                   "(nil nil nil 1)"
                   "(((\"X\" 4)) NIL ((\"ENDBLK\" \"0\" NIL)) 1)")
                  ;; a reference in a reference
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (do (list \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) '(rf)) (progn (setq f1 f n1 nm f (vl-filename-mktemp \"mcy\" nil \".dxf\")) (command \"_.-WBLOCK\" f \"*\") (command \"_.-XREF\" \"_D\" nm) (setq nm (vl-filename-base f)) (command \"_.-XREF\" \"_A\" f '(0.0 0.0) 1.0 1.0 0.0) nil) (list (tb \"BLOCK\") (mapcar '(lambda (x) (if (= n1 (caddr x)) \"nested\" (cl x))) (ct nm)) (length (ct n1))) (progn (command \"_.-XREF\" \"_D\" nm) (list (tblsearch \"BLOCK\" nm) (tblsearch \"BLOCK\" n1))) (progn (vl-file-delete f) (setq f f1) nil))))"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2) nil (((\"X\" 36) (\"X|PB\" 48)) ((\"LINE\" \"0\" nil) (\"CIRCLE\" \"0\" nil) (\"ARC\" \"0\" nil) (\"LWPOLYLINE\" \"0\" nil) (\"TEXT\" \"0\" nil) (\"MTEXT\" \"0\" nil) (\"INSERT\" \"0\" \"X|PB\") (\"POINT\" \"0\" nil) \"nested\") 2) (nil nil) nil)"
                   "((((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2) NIL (((\"X\" 36) (\"X|PB\" 48)) ((\"LINE\" \"0\" NIL) (\"CIRCLE\" \"0\" NIL) (\"ARC\" \"0\" NIL) (\"LWPOLYLINE\" \"0\" NIL) (\"TEXT\" \"0\" NIL) (\"MTEXT\" \"0\" NIL) (\"INSERT\" \"0\" \"X|PB\") (\"POINT\" \"0\" NIL) \"nested\") 2) (NIL NIL) NIL)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test external-references-by-activex
  ;; probes/sunset/probe-xref-command-3.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; AttachExternalReference, Reload, Unload, Bind, Detach
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (progn (defun at () (vla-attachexternalreference (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))) f nm (vlax-3d-point 0.0 0.0 0.0) 1.0 1.0 1.0 0.0 :vlax-false)) (defun er (l / x) (setq x (vl-catch-all-apply 'eval (list l))) (if (vl-catch-all-error-p x) \"ERROR\" x)) nil) (progn (at) (setq bl (vla-item (vla-get-blocks (vla-get-activedocument (vlax-get-acad-object))) nm)) (cl (list (vla-get-isxref bl) (vla-get-path bl) (vla-get-count bl) (rf)))) (progn (vla-reload bl) (cl (list (vla-get-count bl) (if (vla-get-xrefdatabase bl) T) (rf)))) (progn (vla-unload bl) (cl (rf))) (progn (vla-reload bl) (list (er (quote (vla-delete bl))) (progn (vla-bind bl :vlax-false) (cl (rf))))) (list (vla-get-isxref bl) (er (quote (vla-unload bl))) (er (quote (vla-get-path bl)))))))"
                   "(nil (:vlax-true \"F\" 2 (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2)) (2 T (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" nil) (\"INSERT\" \"0\" \"X|BI\")) 2)) (((\"X\" 4)) ((\"X|LX\" 16)) ((\"ENDBLK\" \"0\" nil)) 2) (\"ERROR\" (((\"X\" 0) (\"X$0$BI\" 0)) ((\"X$0$LX\" 0)) ((\"LINE\" \"X$0$LX\" nil) (\"INSERT\" \"0\" \"X$0$BI\")) 2)) (:vlax-false \"ERROR\" \"ERROR\"))"
                   "(NIL (:VLAX-TRUE \"F\" 0 (((\"X\" 4)) NIL ((\"ENDBLK\" \"0\" NIL)) 2)) (2 T (((\"X\" 36) (\"X|BI\" 48)) ((\"X|LX\" 48)) ((\"LINE\" \"X|LX\" NIL) (\"INSERT\" \"0\" \"X|BI\")) 2)) (((\"X\" 4)) ((\"X|LX\" 48)) ((\"ENDBLK\" \"0\" NIL)) 2) (\"ERROR\" (((\"X\" 0) (\"X$0$BI\" 32)) ((\"X$0$LX\" 32)) ((\"LINE\" \"X$0$LX\" NIL) (\"INSERT\" \"0\" \"X$0$BI\")) 2)) (:VLAX-FALSE NIL \"\"))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (fin (list (progn (defun at () (vla-attachexternalreference (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))) f nm (vlax-3d-point 0.0 0.0 0.0) 1.0 1.0 1.0 0.0 :vlax-false)) (defun er (l / x) (setq x (vl-catch-all-apply 'eval (list l))) (if (vl-catch-all-error-p x) \"ERROR\" x)) nil) (progn (at) (setq bl (vla-item (vla-get-blocks (vla-get-activedocument (vlax-get-acad-object))) nm)) (vla-detach bl) (rf)))))"
                   "(nil (nil nil nil 1))"
                   "(NIL (NIL NIL NIL 1))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test layerp-takes-back
  ;; probes/sunset/probe-xref-command-3.lsp and -4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; commands, SETVAR, ENTMOD, ActiveX; not what was made
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (command \"_.-LAYER\" \"_C\" 1 \"LY\" \"\") (command \"_.-LAYER\" \"_C\" 2 \"LY\" \"\") (command \"_.-LAYER\" \"_S\" \"LY\" \"\") (setq p1 (ln \"LY\" 7.0)) (command \"_.-LAYER\" \"_S\" \"0\" \"\") (command \"_.LAYLCK\" p1) (setvar \"CLAYER\" \"LY\") (list (ly) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly))))"
                   "((\"LY\" 2 4) (\"0\" 2 4) (\"0\" 2 0) (\"LY\" 2 0) (\"0\" 2 0) (\"0\" 1 0) (\"0\" 3 0) (\"0\" 3 0))"
                   "((\"LY\" 2 4) (\"0\" 2 4) (\"0\" 2 0) (\"LY\" 2 0) (\"0\" 2 0) (\"0\" 1 0) (\"0\" 3 0) (\"0\" 3 0))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (command \"_.-LAYER\" \"_C\" 4 \"LY\" \"\") (setq d (entget (tblobjname \"LAYER\" \"LY\"))) (entmod (subst '(62 . 5) (assoc 62 d) d)) (vla-put-color (vla-item (vla-get-layers (vla-get-activedocument (vlax-get-acad-object))) \"LY\") 6) (list (ly) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly)) (do '(\"_.LAYERP\") '(ly))))"
                   "((\"0\" 6 0) (\"0\" 5 0) (\"0\" 4 0) (\"0\" 3 0))"
                   "((\"0\" 6 0) (\"0\" 5 0) (\"0\" 4 0) (\"0\" 3 0))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (command \"_.-LAYER\" \"_C\" 4 \"LY\" \"\") (command \"_.-LAYER\" \"_R\" \"LY\" \"LZ\" \"\") (command \"_.-LAYER\" \"_C\" 2 \"LZ\" \"\") (defun lz () (cdr (assoc 62 (tblsearch \"LAYER\" \"LZ\")))) (list (do '(\"_.LAYERP\") '(lz)) (do '(\"_.LAYERP\") '(lz))))"
                   "(4 4)"
                   "(4 3)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test order-of-drawing
  ;; probes/sunset/probe-xref-command.lsp and -4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; DRAWORDER
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (setq l1 (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\"))) l2 (ln \"0\" 1.0) l3 (entmakex '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 9.0 0.0) (40 . 1.0) (1 . \"b\"))) l4 (ln \"0\" 2.0)) (defun nu (h) (vl-position h (mapcar '(lambda (e) (cdr (assoc 5 (entget e)))) (list l1 l2 l3 l4)))) (defun so (/ x d r) (setq x (cdr (assoc 360 (entget (cdr (assoc 330 (entget l1)))))) d (if x (dictsearch x \"ACAD_SORTENTS\"))) (foreach g d (cond ((and (= 331 (car g)) (entget (cdr g))) (setq r (cons (nu (cdr (assoc 5 (entget (cdr g))))) r))) ((and r (= 5 (car g))) (setq r (cons (nu (cdr g)) r))))) (reverse r)) (list (do (list \"_.DRAWORDER\" l1 \"\" \"_F\") (quote (so))) (do (list \"_.DRAWORDER\" l4 \"\" \"\") (quote (so))))"
                   "((0 3 1 0 2 1 3 2) (nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil 0 0 3 3 nil))"
                   "((0 3 1 0 2 1 3 2) (NIL NIL NIL NIL NIL NIL NIL NIL NIL NIL NIL NIL NIL NIL NIL 0 0 3 3 NIL))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (setq l1 (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\"))) l2 (ln \"0\" 1.0) l3 (entmakex '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 9.0 0.0) (40 . 1.0) (1 . \"b\"))) l4 (ln \"0\" 2.0)) (defun nu (h) (vl-position h (mapcar '(lambda (e) (cdr (assoc 5 (entget e)))) (list l1 l2 l3 l4)))) (defun so (/ x d r) (setq x (cdr (assoc 360 (entget (cdr (assoc 330 (entget l1)))))) d (if x (dictsearch x \"ACAD_SORTENTS\"))) (foreach g d (cond ((and (= 331 (car g)) (entget (cdr g))) (setq r (cons (nu (cdr (assoc 5 (entget (cdr g))))) r))) ((and r (= 5 (car g))) (setq r (cons (nu (cdr g)) r))))) (reverse r)) (list (do (list \"_.DRAWORDER\" l1 \"\" \"_A\" l2 \"\") (quote (so))) (do (list \"_.DRAWORDER\" l4 \"\" \"_U\" l3 \"\") (quote (so))))"
                   "((0 1 1 0) (0 1 1 0 2 3 3 2))"
                   "((0 1 1 0) (0 1 1 0 2 3 3 2))")
                  ;; TEXTTOFRONT and HATCHTOBACK
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (setq l1 (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\"))) l2 (ln \"0\" 1.0) l3 (entmakex '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 9.0 0.0) (40 . 1.0) (1 . \"b\"))) l4 (ln \"0\" 2.0)) (defun nu (h) (vl-position h (mapcar '(lambda (e) (cdr (assoc 5 (entget e)))) (list l1 l2 l3 l4)))) (defun so (/ x d r) (setq x (cdr (assoc 360 (entget (cdr (assoc 330 (entget l1)))))) d (if x (dictsearch x \"ACAD_SORTENTS\"))) (foreach g d (cond ((and (= 331 (car g)) (entget (cdr g))) (setq r (cons (nu (cdr (assoc 5 (entget (cdr g))))) r))) ((and r (= 5 (car g))) (setq r (cons (nu (cdr g)) r))))) (reverse r)) (list (do (list \"_.TEXTTOFRONT\" \"_T\") (quote (so))) (do (list \"_.HATCHTOBACK\") (quote (so))))"
                   "((nil 0 nil 1 nil nil nil nil 0 2 1 nil 2 3 3 nil) (nil 0 nil 1 nil nil nil nil 0 2 1 nil 2 3 3 nil))"
                   "((NIL 0 NIL 1 NIL NIL NIL NIL 0 2 1 NIL 2 3 3 NIL) (NIL 0 NIL 1 NIL NIL NIL NIL 0 2 1 NIL 2 3 3 NIL))")
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (setq l1 (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\"))) l2 (ln \"0\" 1.0) l3 (entmakex '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 9.0 0.0) (40 . 1.0) (1 . \"b\"))) l4 (ln \"0\" 2.0)) (defun nu (h) (vl-position h (mapcar '(lambda (e) (cdr (assoc 5 (entget e)))) (list l1 l2 l3 l4)))) (defun so (/ x d r) (setq x (cdr (assoc 360 (entget (cdr (assoc 330 (entget l1)))))) d (if x (dictsearch x \"ACAD_SORTENTS\"))) (foreach g d (cond ((and (= 331 (car g)) (entget (cdr g))) (setq r (cons (nu (cdr (assoc 5 (entget (cdr g))))) r))) ((and r (= 5 (car g))) (setq r (cons (nu (cdr g)) r))))) (reverse r)) (list (do (list \"_.TEXTTOFRONT\" \"\") (quote (so))))"
                   "((nil 0 nil 1 nil nil nil nil 0 2 1 nil 2 3 3 nil))"
                   "((NIL 0 NIL 1 NIL NIL NIL NIL 0 2 1 NIL 2 3 3 NIL))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test vpoint-plan-and-laymch
  ;; probes/sunset/probe-xref-command.lsp and -4.lsp: AutoCAD 2022, BricsCAD V25 and V27 (LAYMCH: AutoCAD)
  (dolist (case '(
                  ;; VPOINT, PLAN
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (setq a (ln \"0\" 0.0)) (defun vw () (mapcar '(lambda (v) (mapcar '(lambda (x) (/ (fix (+ 0.5 (* 1000 x))) 1000.0)) (if (listp (getvar v)) (getvar v) (list (getvar v))))) '(\"VIEWDIR\" \"VIEWTWIST\"))) (list (do (list \"_.VPOINT\" '(1.0 1.0 1.0)) (quote (vw))) (do (list \"_.VPOINT\" \"_R\" 30.0 45.0) (quote (vw))) (do (list \"_.PLAN\" \"_W\") (quote (vw))) (do (list \"_.UCS\" \"_Z\" 30.0) (quote (vw))) (do (list \"_.PLAN\" \"\") (quote (vw))) (do (list \"_.UCS\" \"_S\" \"U1\") (quote nil)) (do (list \"_.UCS\" \"_W\") (quote nil)) (do (list \"_.PLAN\" \"_W\") (quote (vw))) (do (list \"_.PLAN\" \"_U\" \"U1\") (quote (vw))))"
                   "(((1.0 1.0 1.0) (0.0)) ((0.612 0.354 0.707) (0.0)) ((0.0 0.0 1.0) (0.0)) ((0.0 0.0 1.0) (0.0)) ((0.0 0.0 1.0) (5.76)) nil nil ((0.0 0.0 1.0) (0.0)) ((0.0 0.0 1.0) (5.76)))"
                   "(((1.0 1.0 1.0) (0.0)) ((0.612 0.354 0.707) (0.0)) ((0.0 0.0 1.0) (0.0)) ((0.0 0.0 1.0) (0.0)) ((0.0 0.0 1.0) (5.76)) NIL NIL ((0.0 0.0 1.0) (0.0)) ((0.0 0.0 1.0) (5.76)))")
                  ;; LAYMCH
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (setq a (ln \"LX\" 0.0) b (ln \"LY\" 1.0)) (defun la () (mapcar '(lambda (e) (cdr (assoc 8 (entget e)))) (list a b))) (list (do (list \"_.LAYMCH\" a \"\" (list b (list 5.0 1.0 0.0))) (quote (la))) (do (list \"_.LAYMCH\" b \"\" \"_N\" \"0\") (quote (la)))))"
                   "((\"LY\" \"LY\") (\"LY\" \"0\"))"
                   "((\"LY\" \"LY\") (\"LY\" \"0\"))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test external-references-that-differ-warn
  (dolist (case '(("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (command \"_.-XREF\" \"_A\" f (list 0.0 0.0) 1.0 1.0 0.0) (command \"_.-XREF\" \"_U\" nm) (fin nil))" t)
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (command \"_.-XREF\" \"_A\" f)" t)
                  ("(setvar \"CMDECHO\" 0) (vl-load-com) (foreach n '(\"LX\" \"LY\") (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 3) '(6 . \"Continuous\")))) (setq f (vl-filename-mktemp \"mcx\" nil \".dxf\") nm (vl-filename-base f)) (defun cl (x) (cond ((= (type x) 'STR) (vl-string-subst \"X\" nm (vl-string-subst \"F\" f x))) ((not (listp x)) x) ((listp (cdr x)) (mapcar 'cl x)) ((cons (cl (car x)) (cl (cdr x)))))) (defun do (toks show) (while toks (command (car toks)) (setq toks (cdr toks))) (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (cl (eval show))) (defun ln (l y) (entmakex (list '(0 . \"LINE\") (cons 8 l) (list 10 0.0 y 0.0) (list 11 10.0 y 0.0)))) (defun wf (/ a b) (setq a (ln \"LX\" 0.0)) (entmake '((0 . \"BLOCK\") (2 . \"BI\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"LX\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (8 . \"0\") (2 . \"BI\") (10 5.0 5.0 0.0)))) (command \"_.-WBLOCK\" f \"\" '(0.0 0.0) a b \"\") nil) (defun tb (k / d r) (setq d (tblnext k T)) (while d (if (vl-string-search nm (cdr (assoc 2 d))) (setq r (cons (list (cl (cdr (assoc 2 d))) (cdr (assoc 70 d))) r))) (setq d (tblnext k))) (vl-sort r '(lambda (a b) (< (car a) (car b))))) (defun ct (n / e r) (setq e (cdr (assoc -2 (tblsearch \"BLOCK\" n)))) (while e (setq r (cons (mapcar '(lambda (g) (cdr (assoc g (entget e)))) '(0 8 2)) r) e (entnext e))) (reverse r)) (defun rf () (list (tb \"BLOCK\") (tb \"LAYER\") (ct nm) (if (setq s (ssget \"_X\" '((0 . \"INSERT\")))) (sslength s)))) (defun fin (x) (if (findfile f) (vl-file-delete f)) x) (defun ly (/ d) (setq d (tblsearch \"LAYER\" \"LY\")) (list (getvar \"CLAYER\") (cdr (assoc 62 d)) (cdr (assoc 70 d)))) (progn (wf) (command \"_.-XREF\" \"_A\" f (list 0.0 0.0) 1.0 1.0 0.0) (command \"_.-XREF\" \"_D\" nm) (fin nil))" nil)))
    (destructuring-bind (source expected) case
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (is (eq expected (and (search "[external-reference]" (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ source)))) t))
            "~A: ~A" dialect source)))))

(defun %call-with-image-files (function)
  "Call FUNCTION with a directory, its name with a / at the end, of im-a.png, 200 x 100 pixels, 10 per millimeter,
im-b.png, without a resolution, sub/im-a.png, 50 x 40, and im-j.jpg, 1920 x 1200 with 72 per inch: their heads."
  (let ((directory (uiop:ensure-directory-pathname
                    (merge-pathnames (format nil "clal-images-~36R/" (random (expt 36 8) (make-random-state t)))
                                     (uiop:temporary-directory)))))
    (labels ((big (number count) (loop for i from (1- count) downto 0 collect (ldb (byte 8 (* 8 i)) number)))
             (text (string) (map 'list #'char-code string))
             (chunk (type &rest octets) (append (big (length octets) 4) (text type) octets (big 0 4)))
             (png (width height resolution)
               (append '(#x89) (text "PNG") '(13 10 26 10)
                       (apply #'chunk "IHDR" (append (big width 4) (big height 4) '(8 0 0 0 0)))
                       (and resolution (apply #'chunk "pHYs" (append (big resolution 4) (big resolution 4) '(1))))
                       (chunk "IEND")))
             (put (name octets)
               (let ((path (merge-pathnames name directory)))
                 (ensure-directories-exist path)
                 (with-open-file (stream path :direction :output :element-type '(unsigned-byte 8))
                   (write-sequence octets stream)))))
      (unwind-protect
           (progn
             (put "im-a.png" (png 200 100 10000))
             (put "im-b.png" (png 200 100 nil))
             (put "sub/im-a.png" (png 50 40 10000))
             (put "im-j.jpg" (append '(#xFF #xD8 #xFF #xE0) (big 16 2) (text "JFIF") '(0 1 1 1) (big 72 2) (big 72 2) '(0 0)
                                     '(#xFF #xC0) (big 11 2) '(8) (big 1200 2) (big 1920 2) '(1 1 17 0 #xFF #xD9)))
             (funcall function (substitute #\/ #\\ (uiop:native-namestring directory))))
        (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore)))))

(defun %image-source (source dialect directory)
  "SOURCE with the DIRECTORY for @D@ and the product of DIALECT for @P@."
  (loop for (mark . text) in (list (cons "@D@" directory)
                                   (cons "@P@" (if (eq dialect :autocad-2022) "autocad" "bricscad")))
        do (loop for at = (search mark source)
                 while at
                 do (setf source (concatenate 'string (subseq source 0 at) text (subseq source (+ at (length mark)))))))
  source)

(defparameter +image-preamble+
  "(setvar \"CMDECHO\" 0) (vl-load-com) (setvar \"MEASUREMENT\" 1) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (defun sel (e l) (rd (vl-remove-if-not '(lambda (x) (member (car x) l)) (entget e)))) (defun im () (sel i '(10 11 12 13 70 280 281 282 283 290 71 14))) (defun df () (sel (cdr (assoc 340 (entget i))) '(10 11 280 281))) (defun dn () (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= 3 (car g))) (dictsearch (namedobjdict) \"ACAD_IMAGE_DICT\")))) (defun at (f p s r) (command (if (= \"autocad\" \"@P@\") \"_.-IMAGE\" \"_.-IMAGEATTACH\")) (if (= \"autocad\" \"@P@\") (command \"_A\")) (command f p s r) (setq i (entlast)) nil) (defun nb () (if (setq q (ssget \"_X\" '((0 . \"IMAGE\")))) (sslength q) 0)) (setq fa \"@D@im-a.png\" fb \"@D@im-b.png\" fc \"@D@sub/im-a.png\" fj \"@D@im-j.jpg\") (at fa '(1.0 2.0) 1000.0 0.0) ")

(defparameter +clip-preamble+
  "(setvar \"CMDECHO\" 0) (vl-load-com) (defun rd (x) (if (listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x)))) (if (= (type x) 'REAL) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0) x))) (entmake '((0 . \"BLOCK\") (2 . \"BC\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 10.0 0.0))) (entmake '((0 . \"ENDBLK\"))) (setq b (entmakex '((0 . \"INSERT\") (2 . \"BC\") (10 5.0 0.0 0.0) (41 . 2.0) (42 . 2.0) (43 . 2.0) (50 . 0.5)))) (defun xd (e) (cdr (assoc 360 (entget e)))) (defun fi (e / d f) (if (and (xd e) (setq d (dictsearch (xd e) \"ACAD_FILTER\")) (setq f (dictsearch (cdr (assoc -1 d)) \"SPATIAL\"))) (rd (vl-remove-if-not '(lambda (g) (member (car g) '(10 11 210 40 70 71 290))) f)) (if (xd e) \"no filter\"))) ")

(test raster-images
  ;; probes/sunset/probe-image-and-clip.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (%call-with-image-files
   (lambda (directory)
     (dolist (case `(
                     ;; attached: with a resolution, without, another file with a name that is there, the same one again
                     (,+image-preamble+ "(list (im) (df) (dn))"
                      "(((10 1.0 2.0 0.0) (11 100.0 0.0 0.0) (12 0.0 100.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0)) ((10 200.0 100.0 0.0) (11 0.1 0.1 0.0) (280 . 1) (281 . 2)) (\"im-a\"))"
                      "(((10 1.0 2.0 0.0) (11 0.1 0.0 0.0) (12 0.0 0.1 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0) (290 . 0)) ((10 200.0 100.0 0.0) (11 0.1 0.1 0.0) (280 . 1) (281 . 3)) (\"im-a\"))")
                     (,+image-preamble+ "(progn (at fj '(0.0 0.0) 10.0 30.0) (list (im) (df)))"
                      "(((10 0.0 0.0 0.0) (11 3.055 1.764 0.0) (12 -1.764 3.055 0.0) (13 1920.0 1200.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 1919.5 1199.5 0.0)) ((10 1920.0 1200.0 0.0) (11 0.353 0.353 0.0) (280 . 1) (281 . 5)))"
                      "(((10 0.0 0.0 0.0) (11 0.003 0.002 0.0) (12 -0.002 0.003 0.0) (13 1920.0 1200.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 1919.5 1199.5 0.0) (290 . 0)) ((10 1920.0 1200.0 0.0) (11 0.353 0.353 0.0) (280 . 1) (281 . 5)))")
                     (,+image-preamble+ "(progn (at fb '(0.0 0.0) 1000.0 0.0) (list (im) (df) (dn)))"
                      "(((10 0.0 0.0 0.0) (11 5.0 0.0 0.0) (12 0.0 5.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0)) ((10 200.0 100.0 0.0) (11 0.005 0.005 0.0) (280 . 1) (281 . 0)) (\"im-a\" \"im-b\"))"
                      "(((10 0.0 0.0 0.0) (11 0.353 0.0 0.0) (12 0.0 0.353 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0) (290 . 0)) ((10 200.0 100.0 0.0) (11 0.353 0.353 0.0) (280 . 1) (281 . 5)) (\"im-a\" \"im-b\"))")
                     (,+image-preamble+ "(progn (at fc '(0.0 0.0) 1.0 0.0) (command) (list (im) (dn)))"
                      "(((10 1.0 2.0 0.0) (11 100.0 0.0 0.0) (12 0.0 100.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0)) (\"im-a\"))"
                      "(((10 0.0 0.0 0.0) (11 0.0 0.0 0.0) (12 0.0 0.0 0.0) (13 50.0 40.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 49.5 39.5 0.0) (290 . 0)) (\"im-a\" \"im-a_1\"))")
                     (,+image-preamble+ "(progn (at fa '(9.0 0.0) 1.0 0.0) (list (nb) (dn)))"
                      "(2 (\"im-a\"))"
                      "(2 (\"im-a\"))")
                     ;; moved: its sides are vectors; a copy has a reactor of its own
                     (,+image-preamble+ "(progn (command \"_.MOVE\" i \"\" '(0.0 0.0) '(1.0 1.0)) (command \"_.ROTATE\" i \"\" '(2.0 3.0) 90.0) (command \"_.SCALE\" i \"\" '(0.0 0.0) 2.0) (im))"
                      "((10 4.0 6.0 0.0) (11 0.0 200.0 0.0) (12 -200.0 0.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0))"
                      "((10 4.0 6.0 0.0) (11 0.0 0.2 0.0) (12 -0.2 0.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0) (290 . 0))")
                     (,+image-preamble+ "(progn (command \"_.COPY\" i \"\" '(0.0 0.0) '(50.0 0.0)) (setq o i i (entlast)) (list (im) (eq (cdr (assoc 340 (entget o))) (cdr (assoc 340 (entget i)))) (eq (cdr (assoc 360 (entget o))) (cdr (assoc 360 (entget i))))))"
                      "(((10 51.0 2.0 0.0) (11 100.0 0.0 0.0) (12 0.0 100.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0)) T nil)"
                      "(((10 51.0 2.0 0.0) (11 0.1 0.0 0.0) (12 0.0 0.1 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0) (290 . 0)) T NIL)")
                     (,+image-preamble+ "(progn (command \"_.UCS\" \"_Z\" 90.0) (at fa '(1.0 2.0) 1000.0 0.0) (command \"_.UCS\" \"_W\") (im))"
                      "((10 -2.0 1.0 0.0) (11 0.0 100.0 0.0) (12 -100.0 0.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (290 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0))"
                      "((10 -2.0 1.0 0.0) (11 0.0 0.1 0.0) (12 -0.1 0.0 0.0) (13 200.0 100.0 0.0) (70 . 7) (280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0) (290 . 0))")
                     ;; TRANSPARENCY
                     (,+image-preamble+ "(progn (command \"_.TRANSPARENCY\" i \"\" \"_ON\") (setq a (sel i (quote (70)))) (command \"_.TRANSPARENCY\" i \"\" \"_OFF\") (list a (sel i (quote (70)))))"
                      "(((70 . 15)) ((70 . 7)))"
                      "(((70 . 15)) ((70 . 7)))")))
       (destructuring-bind (preamble body autocad bricscad) case
         (loop with source = (concatenate 'string preamble body)
               for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
               for got = (%activex-print dialect (concatenate 'string +property-objects+ (%image-source source dialect directory)))
               do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))))

(test imageclip
  ;; probes/sunset/probe-image-and-clip.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (%call-with-image-files
   (lambda (directory)
     (dolist (case `(
                     ;; a rectangle, OFF, ON, Delete
                     (,+image-preamble+ "(progn (setq u (cadr (assoc 11 (entget i)))) (defun pt (a b) (list (+ 1.0 (* a u 200.0)) (+ 2.0 (* b u 100.0)))) (defun ic (l) (apply 'command (cons \"_.IMAGECLIP\" (cons i l))) (sel i '(70 280 290 71 91 14))) (list (ic (list \"_N\" \"_R\" (pt 0.75 0.75) (pt 0.25 0.25))) (ic '(\"_OFF\")) (ic '(\"_ON\")) (ic (list \"\" \"\" \"\" (pt 0.1 0.1) (pt 2.0 0.8))) (ic '(\"_N\" \"_N\")) (ic '(\"_D\"))))"
                      "(((70 . 7) (280 . 1) (290 . 0) (71 . 1) (91 . 2) (14 49.5 24.5 0.0) (14 149.5 74.5 0.0)) ((70 . 3) (280 . 1) (290 . 0) (71 . 1) (91 . 2) (14 49.5 24.5 0.0) (14 149.5 74.5 0.0)) ((70 . 7) (280 . 1) (290 . 0) (71 . 1) (91 . 2) (14 49.5 24.5 0.0) (14 149.5 74.5 0.0)) ((70 . 7) (280 . 1) (290 . 0) (71 . 1) (91 . 2) (14 19.5 19.5 0.0) (14 199.5 89.5 0.0)) ((70 . 7) (280 . 1) (290 . 0) (71 . 1) (91 . 2) (14 19.5 19.5 0.0) (14 199.5 89.5 0.0)) ((70 . 7) (280 . 0) (290 . 0) (71 . 1) (91 . 2) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0)))"
                      "(((70 . 7) (280 . 1) (71 . 1) (91 . 2) (14 149.5 24.5 0.0) (14 49.5 74.5 0.0) (290 . 0)) ((70 . 3) (280 . 1) (71 . 1) (91 . 2) (14 149.5 24.5 0.0) (14 49.5 74.5 0.0) (290 . 0)) ((70 . 7) (280 . 1) (71 . 1) (91 . 2) (14 149.5 24.5 0.0) (14 49.5 74.5 0.0) (290 . 0)) ((70 . 7) (280 . 1) (71 . 1) (91 . 2) (14 19.5 89.5 0.0) (14 199.5 19.5 0.0) (290 . 0)) ((70 . 7) (280 . 1) (71 . 1) (91 . 2) (14 19.5 89.5 0.0) (14 199.5 19.5 0.0) (290 . 0)) ((70 . 3) (280 . 1) (71 . 1) (91 . 2) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0) (290 . 0)))")
                     ;; a polygon, Invert, two points
                     (,+image-preamble+ "(progn (setq u (cadr (assoc 11 (entget i)))) (defun pt (a b) (list (+ 1.0 (* a u 200.0)) (+ 2.0 (* b u 100.0)))) (defun ic (l) (apply 'command (cons \"_.IMAGECLIP\" (cons i l))) (sel i '(70 280 290 71 91 14))) (list (ic (list \"_N\" \"_P\" (pt 0.2 0.2) (pt 0.8 0.2) (pt 0.8 0.8) \"\")) (ic (list \"_N\" \"_Y\" \"_I\" \"_R\" (pt 0.2 0.2) (pt 0.8 0.8))) (progn (ic (list \"_N\" \"_Y\" \"_P\" (pt 0.2 0.2) (pt 0.8 0.2) \"\")) (command) (sel i '(280 71 91 14)))))"
                      "(((70 . 7) (280 . 1) (290 . 0) (71 . 2) (91 . 4) (14 39.5 79.5 0.0) (14 159.5 79.5 0.0) (14 159.5 19.5 0.0) (14 39.5 79.5 0.0)) ((70 . 7) (280 . 1) (290 . 1) (71 . 1) (91 . 2) (14 39.5 19.5 0.0) (14 159.5 79.5 0.0)) ((280 . 1) (71 . 1) (91 . 2) (14 39.5 19.5 0.0) (14 159.5 79.5 0.0)))"
                      "(((70 . 7) (280 . 1) (71 . 2) (91 . 4) (14 39.5 79.5 0.0) (14 159.5 79.5 0.0) (14 159.5 19.5 0.0) (14 39.5 79.5 0.0) (290 . 0)) ((70 . 7) (280 . 1) (71 . 1) (91 . 2) (14 39.5 79.5 0.0) (14 159.5 19.5 0.0) (290 . 0)) ((280 . 1) (71 . 1) (91 . 2) (14 -0.5 -0.5 0.0) (14 199.5 99.5 0.0)))")))
       (destructuring-bind (preamble body autocad bricscad) case
         (loop with source = (concatenate 'string preamble body)
               for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
               for got = (%activex-print dialect (concatenate 'string +property-objects+ (%image-source source dialect directory)))
               do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))))

(test xclip
  ;; probes/sunset/probe-image-and-clip.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (%call-with-image-files
   (lambda (directory)
     (dolist (case `(
                     ;; a rectangle, OFF, ON, Polyline, Delete
                     (,+clip-preamble+ "(progn (command \"_.XCLIP\" b \"\" \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (setq r (list (fi b))) (command \"_.XCLIP\" b \"\" \"_OFF\") (setq r (cons (assoc 71 (fi b)) r)) (command \"_.XCLIP\" b \"\" \"_ON\") (setq r (cons (assoc 71 (fi b)) r)) (command \"_.XCLIP\" b \"\" \"_P\") (setq r (cons (vl-remove-if-not '(lambda (g) (member (car g) '(0 10 70))) (entget (entlast))) r)) (command \"_.XCLIP\" b \"\" \"_D\") (reverse (cons (fi b) r)))"
                      "(((70 . 2) (10 6.0 1.0 0.0) (10 9.0 4.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (71 . 1) (40 . 0.439) (40 . 0.24) (40 . 0.0) (40 . -2.194) (40 . -0.24) (40 . 0.439) (40 . 0.0) (40 . 1.199) (40 . 0.0) (40 . 0.0) (40 . 0.5) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (290 . 0)) (71 . 0) (71 . 1) ((0 . \"LWPOLYLINE\") (70 . 1) (10 6.0 1.0) (10 9.0 1.0) (10 9.0 4.0) (10 6.0 4.0)) \"no filter\")"
                      "(((70 . 2) (10 6.0 1.0 0.0) (10 9.0 4.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (71 . 1) (40 . 0.439) (40 . 0.24) (40 . 0.0) (40 . -2.194) (40 . -0.24) (40 . 0.439) (40 . 0.0) (40 . 1.199) (40 . 0.0) (40 . 0.0) (40 . 0.5) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (290 . 0)) (71 . 0) (71 . 1) ((0 . \"LWPOLYLINE\") (70 . 1) (10 6.0 1.0) (10 9.0 1.0) (10 9.0 4.0) (10 6.0 4.0)) NIL)")
                     ;; a polygon in place of the old one, Invert, a polyline; in a turned UCS
                     (,+clip-preamble+ "(progn (command \"_.XCLIP\" b \"\" \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (command \"_.XCLIP\" b \"\" \"_N\" \"_Y\" \"_I\" \"_P\" '(6.0 1.0) '(9.0 1.0) '(9.0 4.0) \"\") (setq r (list (fi b))) (command \"_.XCLIP\" b \"\" \"_D\") (setq p (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 6.0 1.0) (10 9.0 1.0) (10 9.0 4.0)))) (command \"_.XCLIP\" b \"\" \"\" \"_S\" p) (setq r (cons (vl-remove-if-not '(lambda (g) (= 10 (car g))) (fi b)) r)) (command \"_.XCLIP\" b \"\" \"_D\") (command \"_.UCS\" \"_Z\" 90.0) (command \"_.XCLIP\" b \"\" \"_N\" \"_R\" '(6.0 1.0) '(9.0 4.0)) (setq r (cons (fi b) r)) (command \"_.XCLIP\" b \"\" \"_P\") (command \"_.UCS\" \"_W\") (reverse (cons (rd (vl-remove-if-not '(lambda (g) (= 10 (car g))) (entget (entlast)))) r)))"
                      "(((70 . 3) (10 6.0 1.0 0.0) (10 9.0 1.0 0.0) (10 9.0 4.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (71 . 1) (40 . 0.439) (40 . 0.24) (40 . 0.0) (40 . -2.194) (40 . -0.24) (40 . 0.439) (40 . 0.0) (40 . 1.199) (40 . 0.0) (40 . 0.0) (40 . 0.5) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (290 . 1)) ((10 6.0 1.0 0.0) (10 9.0 1.0 0.0) (10 9.0 4.0 0.0)) ((70 . 2) (10 6.0 1.0 0.0) (10 9.0 4.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (71 . 1) (40 . 0.439) (40 . 0.24) (40 . 0.0) (40 . -2.194) (40 . -0.24) (40 . 0.439) (40 . 0.0) (40 . 1.199) (40 . 0.0) (40 . 0.0) (40 . 0.5) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . -1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (290 . 0)) ((10 -1.0 6.0) (10 -1.0 9.0) (10 -4.0 9.0) (10 -4.0 6.0)))"
                      "(((70 . 3) (10 6.0 1.0 0.0) (10 9.0 1.0 0.0) (10 9.0 4.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (71 . 1) (40 . 0.439) (40 . 0.24) (40 . 0.0) (40 . -2.194) (40 . -0.24) (40 . 0.439) (40 . 0.0) (40 . 1.199) (40 . 0.0) (40 . 0.0) (40 . 0.5) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (290 . 0)) ((10 6.0 1.0 0.0) (10 9.0 1.0 0.0) (10 9.0 4.0 0.0)) ((70 . 2) (10 6.0 1.0 0.0) (10 9.0 4.0 0.0) (210 0.0 0.0 1.0) (11 0.0 0.0 0.0) (71 . 1) (40 . 0.439) (40 . 0.24) (40 . 0.0) (40 . -2.194) (40 . -0.24) (40 . 0.439) (40 . 0.0) (40 . 1.199) (40 . 0.0) (40 . 0.0) (40 . 0.5) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (40 . 0.0) (40 . -1.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 0.0) (290 . 0)) ((10 -1.0 6.0) (10 -1.0 9.0) (10 -4.0 9.0) (10 -4.0 6.0)))")))
       (destructuring-bind (preamble body autocad bricscad) case
         (loop with source = (concatenate 'string preamble body)
               for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
               for got = (%activex-print dialect (concatenate 'string +property-objects+ (%image-source source dialect directory)))
               do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))))

(test a-copy-has-its-own-extension-dictionary
  ;; probes/sunset/probe-image-and-clip-2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (%call-with-image-files
   (lambda (directory)
     (dolist (case `(
                     ;; COPY, MIRROR of a clipped insert; COPY, vla-Copy and -ARRAY of a line with a record
                     (,+clip-preamble+ "(progn (command \"_.XCLIP\" b \"\" \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (command \"_.COPY\" b \"\" '(0.0 0.0) '(50.0 0.0)) (setq c (entlast)) (command \"_.MIRROR\" b \"\" '(0.0 0.0) '(0.0 10.0) \"_N\") (setq m (entlast)) (command \"_.XCLIP\" b \"\" \"_D\") (list (eq (xd c) (xd m)) (assoc 70 (fi c)) (assoc 70 (fi m)) (fi b)))"
                      "(nil (70 . 2) (70 . 2) \"no filter\")"
                      "(NIL (70 . 2) (70 . 2) NIL)")
                     (,+clip-preamble+ "(progn (setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) x (entmakex '((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (1 . \"hello\")))) (vlax-invoke (vlax-ename->vla-object l) 'GetExtensionDictionary) (dictadd (xd l) \"MINE\" x) (defun own (e) (list (eq (xd l) (xd e)) (assoc 1 (dictsearch (xd e) \"MINE\")))) (command \"_.COPY\" l \"\" '(0.0 0.0) '(0.0 5.0)) (setq r (list (own (entlast)))) (vlax-invoke (vlax-ename->vla-object l) 'Copy) (setq r (cons (own (entlast)) r)) (command \"_.-ARRAY\" l \"\" \"_R\" 1 2 3.0) (cons (own (entlast)) r))"
                      "((nil (1 . \"hello\")) (nil (1 . \"hello\")) (nil (1 . \"hello\")))"
                      "((NIL (1 . \"hello\")) (NIL (1 . \"hello\")) (NIL (1 . \"hello\")))")))
       (destructuring-bind (preamble body autocad bricscad) case
         (loop with source = (concatenate 'string preamble body)
               for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
               for got = (%activex-print dialect (concatenate 'string +property-objects+ (%image-source source dialect directory)))
               do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))))

(test image-commands-of-autocad
  ;; probes/sunset/probe-image-and-clip.lsp: BricsCAD does not know -IMAGE and -IMAGEADJUST
  (%call-with-image-files
   (lambda (directory)
     (let ((dialect :autocad-2022)
           (source (concatenate 'string +image-preamble+
                                "(progn (defun ig (o n) (command \"_.-IMAGE\" o n) (list (nb) (dn) (if (dn) (cdr (assoc 280 (df)))))) (command \"_.-IMAGEADJUST\" i \"\" \"_B\" 60) (command \"_.-IMAGEADJUST\" i \"\" \"_C\" 40) (command \"_.-IMAGEADJUST\" i \"\" \"_F\" 120 20) (list (sel i '(281 282 283)) (ig \"_U\" \"im-a\") (ig \"_R\" \"*\") (progn (command \"_.-IMAGE\" \"_P\" \"im-a\" fb) (vl-filename-base (cdr (assoc 1 (entget (cdr (assoc 340 (entget i)))))))) (ig \"_D\" \"im-a\")))")))
       (is (string-equal "(((281 . 60) (282 . 40) (283 . 20)) (1 (\"im-a\") 0) (1 (\"im-a\") 1) \"im-b\" (0 nil nil))"
                         (%activex-print dialect (concatenate 'string +property-objects+ (%image-source source dialect directory)))))))))

(test images-and-boundaries-that-differ-warn
  (%call-with-image-files
   (lambda (directory)
     (dolist (case '(("(command \"_.IMAGECLIP\" i \"_N\" \"_I\" \"_R\" '(2.0 3.0) '(9.0 9.0))" "Invert for a boundary") ("(command \"_.IMAGECLIP\" i \"_D\")" "IMAGECLIP Delete")
                     ("(command \"_.TRANSPARENCY\" i \"\" \"_ON\")" nil)))
       (destructuring-bind (body warning) case
         (dolist (dialect '(:autocad-2022 :bricscad-v27))
           (let* ((source (concatenate 'string +image-preamble+ body))
                  (said (nth-value 1 (%rules-run dialect (concatenate 'string +property-objects+ (%image-source source dialect directory))))))
             ;; -IMAGE and -IMAGEATTACH are of one product each
             (is (search "[edit-option]" said))
             (is (eq (and warning t) (and (search (or warning "TRANSPARENCY") said) t)) "~A: ~A" dialect body))))))))

(test entmod-of-objects
  ;; probes/sunset/probe-entmod-objects.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; an XRECORD: another value, one more, the marker alone, no marker, 280
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (list (md x (subst '(1 . \"b\") '(1 . \"a\") (entget x))) (md x (append (entget x) '((40 . 2.5)))))"
                   "((T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"a\") (1 . \"b\"))) (T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"a\") (1 . \"b\") (1 . \"a\") (1 . \"b\") (40 . 2.5))))"
                   "((T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"b\"))) (T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"b\") (40 . 2.5))))")
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (list (md x (list (cons -1 x) '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\"))) (md x (list (cons -1 x) '(100 . \"AcDbXrecord\") '(1 . \"y\"))) (md x (list (cons -1 x) '(1 . \"z\"))))"
                   "((T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"a\"))) (T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"a\") (1 . \"y\"))) (T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"a\") (1 . \"y\"))))"
                   "((T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1))) (T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1) (1 . \"y\"))) (T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 1))))")
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (list (md x (subst '(280 . 0) '(280 . 1) (entget x))) (progn (regapp \"EOAPP\") (entmod (list (cons -1 x) '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") '(-3 (\"EOAPP\" (1000 . \"s\"))))) (assoc -3 (entget x '(\"EOAPP\")))))"
                   "((T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (280 . 0) (1 . \"a\") (1 . \"a\"))) (-3 (\"EOAPP\" (1000 . \"s\"))))"
                   "((T ((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (1 . \"a\"))) (-3 (\"EOAPP\" (1000 . \"s\"))))")
                  ;; a DICTIONARY: 281, the name of an entry, one more, another object, none; the root one
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (list (md k (subst '(281 . 0) '(281 . 1) (entget k))) (md k (subst '(3 . \"V\") '(3 . \"W\") (entget k))) (md k (append (entget k) (list '(3 . \"U\") (cons 350 x)))) (cdr (assoc 1 (dictsearch k \"U\"))) (md k (vl-remove-if '(lambda (p) (member (car p) '(3 350 360))) (entget k))))"
                   "((T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 0) (3 . \"W\") (350 . E))) (T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 0) (3 . \"V\") (350 . E))) (T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 0) (3 . \"U\") (350 . E) (3 . \"V\") (350 . E))) \"a\" (T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 0))))"
                   "((T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (281 . 0) (3 . \"W\") (350 . E))) (T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (281 . 0) (3 . \"V\") (350 . E))) (T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (281 . 0) (3 . \"U\") (350 . E) (3 . \"V\") (350 . E))) \"a\" (T ((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (281 . 0))))")
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (progn (setq s2 (xr \"s2\")) (entmod (mapcar '(lambda (p) (if (and (= 350 (car p)) (eq w (cdr p))) (cons 350 s2) p)) (entget k))) (cdr (assoc 1 (dictsearch k \"W\"))))"
                   "\"s2\""
                   "\"s2\"")
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (progn (entmod (subst '(3 . \"X2\") '(3 . \"X1\") (entget (namedobjdict)))) (list (if (dictsearch (namedobjdict) \"X1\") T) (if (dictsearch (namedobjdict) \"X2\") T)))"
                   "(nil T)"
                   "(NIL T)")
                  ;; a GROUP, a multiline style, a LAYOUT
                  ("(vl-load-com) (defun g (e) (mapcar '(lambda (p) (if (= (type (cdr p)) 'ENAME) (cons (car p) 'E) p)) (vl-remove-if '(lambda (p) (member (car p) '(-1 5 102 330))) (entget e)))) (defun xr (s) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 s)))) (defun md (e l) (list (if (entmod l) T) (g e))) (dictadd (namedobjdict) \"X1\" (setq x (xr \"a\"))) (setq k (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\") (280 . 0) (281 . 1)))) (dictadd (namedobjdict) \"K1\" k) (dictadd k \"W\" (setq w (xr \"w\"))) (progn (setvar \"CMDECHO\" 0) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (command \"_.-GROUP\" \"_C\" \"GG\" \"\" (entlast) \"\") (defun ob (a b) (cdr (assoc -1 (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) a))) b)))) (setq gr (ob \"ACAD_GROUP\" \"GG\") s (ob \"ACAD_MLINESTYLE\" \"STANDARD\") la (ob \"ACAD_LAYOUT\" \"Model\")) (list (md gr (subst '(300 . \"text\") (assoc 300 (entget gr)) (entget gr))) (md gr (subst '(71 . 0) '(71 . 1) (entget gr))) (cdr (assoc 3 (cadr (md s (subst '(3 . \"text\") (assoc 3 (entget s)) (entget s)))))) (assoc 44 (cadr (md la (subst '(44 . 123.0) (assoc 44 (entget la)) (entget la)))))))"
                   "((T ((0 . \"GROUP\") (100 . \"AcDbGroup\") (300 . \"text\") (70 . 0) (71 . 1) (340 . E))) (T ((0 . \"GROUP\") (100 . \"AcDbGroup\") (300 . \"text\") (70 . 0) (71 . 0) (340 . E))) \"text\" (44 . 123.0))"
                   "((T ((0 . \"GROUP\") (100 . \"AcDbGroup\") (300 . \"text\") (70 . 0) (71 . 1) (340 . E))) (T ((0 . \"GROUP\") (100 . \"AcDbGroup\") (300 . \"text\") (70 . 0) (71 . 0) (340 . E))) \"text\" (44 . 123.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test bounding-boxes-of-entities
  ;; probes/sunset/probe-bounding-boxes.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; thickness, the plane of the entity, an elevation after the vertices
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (mk (append li '((39 . 2.0)))) (mk (append ci '((210 1.0 0.0 0.0)))) (mk (append ar (list up))) (mk (append pw (list up))) (mk (append pw '((38 . 3.0)))))"
                   "(((1.0 1.0 0.0) (4.0 2.0 2.0)) ((0.0 3.0 3.0) (0.0 7.0 7.0)) ((-6.755 5.959 0.0) (-3.398 7.0 0.0)) ((-4.0 -2.0 0.0) (0.0 3.125 0.0)) ((0.0 -2.0 3.0) (4.0 3.125 3.0)))"
                   "(((1.0 1.0 0.0) (4.0 2.0 2.0)) ((0.0 3.0 3.0) (0.0 7.0 7.0)) ((-6.755 5.959 0.0) (-3.398 7.0 0.0)) ((-4.0 -2.0 0.0) (0.0 3.125 0.0)) ((0.0 -2.0 3.0) (4.0 3.125 3.0)))")
                  ;; old polylines: a bulge, of space, faces
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (pl nil '(((10 0.0 0.0 0.0) (42 . 1.0)) ((10 4.0 0.0 0.0)) ((10 4.0 3.0 0.0)))) (pl '((70 . 8)) '(((10 0.0 0.0 0.0) (70 . 32)) ((10 4.0 0.0 5.0) (70 . 32)))) (pl '((70 . 64) (71 . 3) (72 . 1)) '(((10 1.0 1.0 0.0) (70 . 192)) ((10 4.0 1.0 0.0) (70 . 192)) ((10 4.0 3.0 1.0) (70 . 192)) ((10 0.0 0.0 0.0) (70 . 128) (71 . 1) (72 . 2) (73 . 3)))))"
                   "(((0.0 -2.0 0.0) (4.0 3.0 0.0)) ((0.0 0.0 0.0) (4.0 0.0 5.0)) ((1.0 1.0 0.0) (4.0 3.0 1.0)))"
                   "(((0.0 -2.0 0.0) (4.0 3.0 0.0)) ((0.0 0.0 0.0) (4.0 0.0 5.0)) ((1.0 1.0 0.0) (4.0 3.0 1.0)))")
                  ;; texts: as they are, slanted, backwards, upside down, justified, empty
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (tx nil) (tx '((50 . 0.5235987755982988))) (tx '((51 . 0.3490658503988659))) (tx '((51 . -0.3490658503988659))))"
                   "(((1.0 0.265 0.0) (7.211 3.5 0.0)) ((-0.25 0.363 0.0) (6.746 6.27 0.0)) ((0.732 0.265 0.0) (8.121 3.5 0.0)) ((0.09 0.265 0.0) (7.478 3.5 0.0)))"
                   "(((1.28 0.265 0.0) (6.977 3.5 0.0)) ((-0.008 0.503 0.0) (6.544 6.154 0.0)) ((1.28 0.265 0.0) (7.651 3.5 0.0)) ((1.28 0.265 0.0) (6.303 3.5 0.0)))")
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (tx '((71 . 2))) (tx '((71 . 4))) (tx '((72 . 4) (11 1.0 1.0 0.0))) (tx '((72 . 2) (11 1.0 1.0 0.0)))  (mk '((0 . \"TEXT\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"\"))))"
                   "(((-5.211 0.265 0.0) (1.0 3.5 0.0)) ((1.0 -1.5 0.0) (7.211 1.735 0.0)) ((-2.105 -0.617 0.0) (4.105 2.617 0.0)) ((-5.211 0.265 0.0) (1.0 3.5 0.0)) \"Automation Error. Null extents\")"
                   "(((-4.418 0.265 0.0) (1.28 3.5 0.0)) ((1.28 -2.97 0.0) (6.977 0.265 0.0)) ((-1.826 -0.617 0.0) (3.872 2.617 0.0)) ((-4.931 0.265 0.0) (0.766 3.5 0.0)) ((1e+80 1e+80 1e+80) (-1e+80 -1e+80 -1e+80)))")
                  ;; MTEXT: attached, with a width, narrower than a word, turned, empty
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (mt 0.0 1 \"Hxg\\\\Pab\" nil) (mt 0.0 5 \"Hxg\\\\Pab\" nil) (mt 0.0 9 \"Hxg\\\\Pab\" nil) (mt 30.0 2 \"Hxg\\\\Pab\" nil) (mt 5.0 1 \"Hxg Hxg\" nil) (mt 0.0 1 \"Hxg\" '((11 0.0 1.0 0.0))) (mt 0.0 1 \"\" nil))"
                   "(((1.0 3.292 0.0) (6.697 10.0 0.0)) ((-1.849 6.646 0.0) (3.849 13.354 0.0)) ((-4.697 10.0 0.0) (1.0 16.708 0.0)) ((-14.0 3.292 0.0) (16.0 10.0 0.0)) ((1.0 2.598 0.0) (6.0 10.0 0.0)) ((1.0 10.0 0.0) (4.235 15.697 0.0)) ((1.0 7.5 0.0) (1.0 10.0 0.0)))"
                   "(((1.0 3.292 0.0) (6.697 10.0 0.0)) ((-1.849 6.646 0.0) (3.849 13.354 0.0)) ((-4.697 10.0 0.0) (1.0 16.708 0.0)) ((-14.0 3.292 0.0) (16.0 10.0 0.0)) ((1.0 2.598 0.0) (6.0 10.0 0.0)) ((1.0 10.0 0.0) (4.235 15.697 0.0)) ((1.0 7.5 0.0) (1.0 10.0 0.0)))")
                  ;; hatches by their loops
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (ha '((92 . 2) (72 . 1) (73 . 1) (93 . 2) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (97 . 0))) (ha (list '(92 . 1) '(93 . 2) '(72 . 2) '(10 5.0 5.0) '(40 . 2.0) '(50 . 0.0) (cons 51 pi) '(73 . 1) '(72 . 1) '(10 3.0 5.0) '(11 7.0 5.0) '(97 . 0))))"
                   "(((0.0 -2.0 0.0) (4.0 0.0 0.0)) ((3.0 5.0 0.0) (7.0 7.0 0.0)))"
                   "(((0.0 -2.0 0.0) (4.0 0.0 0.0)) ((3.0 5.0 0.0) (7.0 7.0 0.0)))")
                  ;; an image, and one that is clipped; what has no box
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (progn (setq dr (entmakex '((0 . \"IMAGEDEF\") (100 . \"AcDbRasterImageDef\") (90 . 0) (1 . \"none.png\") (10 200.0 100.0) (11 1.0 1.0) (280 . 1) (281 . 0)))) (defun im (l) (mk (append (list '(0 . \"IMAGE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbRasterImage\") '(90 . 0) '(10 10.0 20.0 0.0) '(11 0.05 0.0 0.0) '(12 0.0 0.05 0.0) '(13 200.0 100.0) (cons 340 dr) '(70 . 7)) l))) (list (im '((280 . 0) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (91 . 2) (14 -0.5 -0.5) (14 199.5 99.5))) (im '((280 . 1) (281 . 50) (282 . 50) (283 . 0) (71 . 1) (91 . 2) (14 19.5 19.5) (14 99.5 59.5))) (rd (getvar \"EXTMAX\")) (sslength (ssget \"_X\"))))"
                   "(((10.0 20.0 0.0) (20.0 25.0 0.0)) ((11.0 22.0 0.0) (15.0 24.0 0.0)) (21.0 25.0 0.0) 10)"
                   "(((10.0 20.0 0.0) (20.0 25.0 0.0)) ((11.0 22.0 0.0) (15.0 24.0 0.0)) (21.0 25.0 0.0) 10)")
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (list (mk xl) (mk '((0 . \"RAY\") (100 . \"AcDbEntity\") (100 . \"AcDbRay\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0))))"
                   "(\"Automation Error. Invalid extents\" \"Automation Error. Invalid extents\")"
                   "(((1e+80 1e+80 1e+80) (-1e+80 -1e+80 -1e+80)) ((1e+80 1e+80 1e+80) (-1e+80 -1e+80 -1e+80)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test bounding-boxes-of-inserts
  ;; probes/sunset/probe-bounding-boxes.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; curves in the block, scaled, mirrored and turned: the box of the box
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (progn (bk \"BC\" (list ci)) (bk \"BP\" (list pw)) (list (bx (in \"BC\" 1.0 1.0 0.0)) (bx (in \"BC\" 2.0 3.0 0.0)) (bx (in \"BC\" -1.0 1.0 0.0)) (bx (in \"BC\" 1.0 1.0 (/ pi 6))) (bx (in \"BP\" 2.0 1.0 (/ pi 6)))))"
                   "(((103.0 53.0 0.0) (107.0 57.0 0.0)) ((106.0 59.0 0.0) (114.0 71.0 0.0)) ((93.0 53.0 0.0) (97.0 57.0 0.0)) ((99.098 54.098 0.0) (104.562 59.562 0.0)) ((98.438 48.268 0.0) (107.928 56.706 0.0)))"
                   "(((103.0 53.0 0.0) (107.0 57.0 0.0)) ((106.0 59.0 0.0) (114.0 71.0 0.0)) ((93.0 53.0 0.0) (97.0 57.0 0.0)) ((99.098 54.098 0.0) (104.562 59.562 0.0)) ((98.438 48.268 0.0) (107.928 56.706 0.0)))")
                  ;; blocks in blocks, a base point, the plane of the insert
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (progn (bk \"BC\" (list ci)) (bk \"N2\" '(((0 . \"INSERT\") (2 . \"BC\") (10 1.0 2.0 0.0) (41 . 2.0) (42 . 2.0) (43 . 2.0) (50 . 0.5235987755982988)))) (bk \"N3\" (list '((0 . \"INSERT\") (2 . \"N2\") (10 1.0 0.0 0.0) (41 . 1.0) (42 . 2.0) (43 . 1.0) (50 . 0.3)) li)) (entmake '((0 . \"BLOCK\") (2 . \"BB\") (70 . 0) (10 1.0 1.0 0.0))) (entmake li) (entmake '((0 . \"ENDBLK\"))) (list (bx (in \"N2\" 1.0 1.0 0.0)) (bx (in \"N3\" 2.0 1.0 (/ pi 6))) (bx (in \"BB\" 1.0 1.0 0.0)) (mk '((0 . \"INSERT\") (2 . \"BB\") (10 1.0 2.0 3.0) (210 1.0 0.0 0.0)))))"
                   "(((99.196 60.196 0.0) (110.124 71.124 0.0)) ((57.1 38.613 0.0) (107.547 92.191 0.0)) ((100.0 50.0 0.0) (103.0 51.0 0.0)) ((3.0 1.0 2.0) (3.0 4.0 3.0)))"
                   "(((99.196 60.196 0.0) (110.124 71.124 0.0)) ((57.1 38.613 0.0) (107.547 92.191 0.0)) ((100.0 50.0 0.0) (103.0 51.0 0.0)) ((3.0 1.0 2.0) (3.0 4.0 3.0)))")
                  ;; attributes: seen, not seen, constant, not given; rows and columns; a frozen layer; nothing, an XLINE
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (progn (defun ad (f) (list '(0 . \"ATTDEF\") '(10 0.0 0.0 0.0) '(40 . 2.5) '(1 . \"value\") '(3 . \"prompt\") '(2 . \"TAGTAG\") (cons 70 f))) (defun wa (f) (entmake '((0 . \"INSERT\") (66 . 1) (2 . \"BA\") (10 100.0 50.0 0.0))) (entmake (list '(0 . \"ATTRIB\") '(10 200.0 50.0 0.0) '(40 . 2.5) '(1 . \"Hxg\") '(2 . \"TAGTAG\") (cons 70 f))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (bk \"BA\" (list li (ad 0))) (bk \"BK\" (list li (ad 2))) (list (wa 0) (wa 1) (bx (in \"BA\" 1.0 1.0 0.0)) (bx (in \"BK\" 1.0 1.0 0.0)) (mk '((0 . \"INSERT\") (100 . \"AcDbEntity\") (100 . \"AcDbMInsertBlock\") (2 . \"BA\") (10 100.0 50.0 0.0) (70 . 3) (71 . 2) (44 . 10.0) (45 . 20.0)))))"
                   "(((101.0 49.265 0.0) (206.211 52.5 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)) ((100.0 49.959 0.0) (108.349 52.5 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)))"
                   "(((101.0 49.265 0.0) (205.977 52.5 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)) ((100.044 49.959 0.0) (108.204 52.5 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (if (listp x) (mapcar 'rd x) (/ (fix (+ (* 1000.0 x) (if (minusp x) -0.5 0.5))) 1000.0))) (defun bx (e / a b r) (if e (if (vl-catch-all-error-p (setq r (vl-catch-all-apply (function (lambda () (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b)))))) (vl-catch-all-error-message r) (rd (list (vlax-safearray->list a) (vlax-safearray->list b)))) \"not made\")) (defun mk (l) (bx (entmakex l))) (defun bk (n l) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (foreach e l (entmake e)) (entmake '((0 . \"ENDBLK\")))) (defun in (n xs ys r) (entmakex (list '(0 . \"INSERT\") (cons 2 n) '(10 100.0 50.0 0.0) (cons 41 xs) (cons 42 ys) (cons 43 1.0) (cons 50 r)))) (setq li '((0 . \"LINE\") (10 1.0 1.0 0.0) (11 4.0 2.0 0.0)) ci '((0 . \"CIRCLE\") (10 5.0 5.0 0.0) (40 . 2.0)) ar '((0 . \"ARC\") (10 5.0 5.0 0.0) (40 . 2.0) (50 . 0.5) (51 . 2.5)) pw '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 1) (10 0.0 0.0) (42 . 1.0) (10 4.0 0.0) (42 . 0.0) (10 4.0 3.0) (42 . 0.5)) xl '((0 . \"XLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbXline\") (10 1.0 1.0 0.0) (11 1.0 0.0 0.0)) up '(210 0.0 0.0 -1.0)) (defun tx (l) (mk (append '((0 . \"TEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 1.0 1.0 0.0) (40 . 2.5) (1 . \"Hxg\")) l))) (defun mt (w at s l) (mk (append (list '(0 . \"MTEXT\") '(100 . \"AcDbEntity\") '(100 . \"AcDbMText\") '(10 1.0 10.0 0.0) '(40 . 2.5) (cons 41 w) (cons 71 at) (cons 1 s)) l))) (defun ha (l) (mk (append '((0 . \"HATCH\") (100 . \"AcDbEntity\") (100 . \"AcDbHatch\") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . \"SOLID\") (70 . 1) (71 . 0) (91 . 1)) l '((75 . 0) (76 . 1) (98 . 0))))) (defun pl (h vs) (entmake (append '((0 . \"POLYLINE\") (66 . 1)) h)) (foreach v vs (entmake (cons '(0 . \"VERTEX\") v))) (entmake '((0 . \"SEQEND\"))) (bx (entlast))) (progn (bk \"B0\" nil) (bk \"BX\" (list li xl)) (bk \"BY\" '(((0 . \"INSERT\") (2 . \"BX\") (10 0.0 0.0 0.0)))) (list (bx (in \"B0\" 1.0 1.0 0.0)) (bx (in \"BX\" 1.0 1.0 0.0)) (bx (in \"BY\" 1.0 1.0 0.0))))"
                   "(\"Automation Error. Null extents\" \"Automation Error. Invalid extents\" \"Automation Error. Invalid extents\")"
                   "(((1e+80 1e+80 1e+80) (-1e+80 -1e+80 -1e+80)) ((101.0 51.0 0.0) (104.0 52.0 0.0)) ((101.0 51.0 0.0) (104.0 52.0 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test undo-over-several-calls
  ;; probes/sunset/probe-more-commands-4.lsp and -5.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the number, Mark and Back, RETURN, one token a call
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (foreach y '(1 2 3 4 5 6) (command \"_.LINE\" (list 0.0 y) (list 5.0 y) \"\")) (list (do1 '(\"_.UNDO\" 2)) (nl) (do1 '(\"_.UNDO\" \"1\")) (nl) (do1 '(\"_.UNDO\" \"\")) (nl) (do1 '(\"_.UNDO\" \"_M\")) (getvar \"UNDOMARKS\") (progn (command \"_.LINE\" '(0.0 8.0) '(5.0 8.0) \"\") (command \"_.LINE\" '(0.0 9.0) '(5.0 9.0) \"\") (nl)) (do1 '(\"_.UNDO\" \"_B\")) (nl) (getvar \"UNDOMARKS\")))"
                   "(0 5 0 4 0 3 0 1 5 0 3 0)"
                   "(0 5 0 4 0 3 0 1 5 0 3 0)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test vplayer-freezes-layers-in-viewports
  ;; probes/sunset/probe-more-commands-4.lsp and -5.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; Freeze and Thaw, with Select, All and RETURN on the sheet
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (foreach n '(\"L1\" \"L2\" \"L3\" \"M2\") (ly n)) (setq l1 (ln 0.0 0.0 \"L1\") l2 (ln 0.0 10.0 \"L2\") l3 (ln 0.0 20.0 \"L3\")) (setvar \"CTAB\" (car (layoutlist))) (setq v1 (ssname (ssget \"_X\" (list '(0 . \"VIEWPORT\") (cons 410 (getvar \"CTAB\")) '(-4 . \"/=\") '(69 . 1))) 0)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (defun fz (v) (mapcar '(lambda (p) (cdr (assoc 2 (entget (cdr p))))) (vl-remove-if-not '(lambda (p) (and (= 331 (car p)) (= \"LAYER\" (cdr (assoc 0 (entget (cdr p))))))) (entget v)))) (defun f70 (n) (cdr (assoc 70 (tblsearch \"LAYER\" n)))) (defun vv (toks) (list (do1 (cons \"_.VPLAYER\" toks)) (fz v1) (fz v2))) (list (vv (list \"_F\" \"L1\" \"_S\" v1 \"\" \"\")) (vv '(\"_F\" \"L2,L3\" \"_A\" \"\")) (vv (list \"_T\" \"L*\" \"_S\" v2 \"\" \"\")) (vv '(\"_T\" \"L2\" \"\" \"\"))))"
                   "((0 (\"L1\") nil) (0 (\"L1\" \"L2\" \"L3\") (\"L2\" \"L3\")) (0 (\"L1\" \"L2\" \"L3\") nil) (0 (\"L1\" \"L2\" \"L3\") nil))"
                   "((0 (\"L1\") NIL) (0 (\"L1\" \"L2\" \"L3\") (\"L2\" \"L3\")) (0 (\"L1\" \"L2\" \"L3\") NIL) (0 (\"L1\" \"L2\" \"L3\") NIL))")
                  ;; Newfrz, Vpvisdflt, Reset; a new viewport
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (foreach n '(\"L1\" \"L2\" \"L3\" \"M2\") (ly n)) (setq l1 (ln 0.0 0.0 \"L1\") l2 (ln 0.0 10.0 \"L2\") l3 (ln 0.0 20.0 \"L3\")) (setvar \"CTAB\" (car (layoutlist))) (setq v1 (ssname (ssget \"_X\" (list '(0 . \"VIEWPORT\") (cons 410 (getvar \"CTAB\")) '(-4 . \"/=\") '(69 . 1))) 0)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (defun fz (v) (mapcar '(lambda (p) (cdr (assoc 2 (entget (cdr p))))) (vl-remove-if-not '(lambda (p) (and (= 331 (car p)) (= \"LAYER\" (cdr (assoc 0 (entget (cdr p))))))) (entget v)))) (defun f70 (n) (cdr (assoc 70 (tblsearch \"LAYER\" n)))) (defun vv (toks) (list (do1 (cons \"_.VPLAYER\" toks)) (fz v1) (fz v2))) (list (vv '(\"_N\" \"N1,N2\" \"\")) (f70 \"N1\") (vv '(\"_V\" \"L3\" \"_F\" \"\")) (f70 \"L3\") (vv '(\"_R\" \"*\" \"_A\" \"\")) (vv '(\"_V\" \"L3\" \"_T\" \"\")) (f70 \"L3\") (progn (command \"_.MVIEW\" '(6.0 5.0) '(9.0 7.0)) (fz (entlast)))))"
                   "((0 (\"N1\" \"N2\") (\"N1\" \"N2\")) 2 (0 (\"N1\" \"N2\") (\"N1\" \"N2\")) 2 (0 (\"L3\" \"N1\" \"N2\") (\"L3\" \"N1\" \"N2\")) (0 (\"L3\" \"N1\" \"N2\") (\"L3\" \"N1\" \"N2\")) 0 (\"N1\" \"N2\"))"
                   "((0 (\"N1\" \"N2\") (\"N1\" \"N2\")) 2 (0 (\"N1\" \"N2\") (\"N1\" \"N2\")) 2 (0 (\"N1\" \"N2\" \"L3\") (\"N1\" \"N2\" \"L3\")) (0 (\"N1\" \"N2\" \"L3\") (\"N1\" \"N2\" \"L3\")) 0 (\"N1\" \"N2\"))")
                  ;; in a viewport: Current, eXcept, RETURN, the current layer; two options; a name that is not there; the groups of ENTMOD
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (foreach n '(\"L1\" \"L2\" \"L3\" \"M2\") (ly n)) (setq l1 (ln 0.0 0.0 \"L1\") l2 (ln 0.0 10.0 \"L2\") l3 (ln 0.0 20.0 \"L3\")) (setvar \"CTAB\" (car (layoutlist))) (setq v1 (ssname (ssget \"_X\" (list '(0 . \"VIEWPORT\") (cons 410 (getvar \"CTAB\")) '(-4 . \"/=\") '(69 . 1))) 0)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (defun fz (v) (mapcar '(lambda (p) (cdr (assoc 2 (entget (cdr p))))) (vl-remove-if-not '(lambda (p) (and (= 331 (car p)) (= \"LAYER\" (cdr (assoc 0 (entget (cdr p))))))) (entget v)))) (defun f70 (n) (cdr (assoc 70 (tblsearch \"LAYER\" n)))) (defun vv (toks) (list (do1 (cons \"_.VPLAYER\" toks)) (fz v1) (fz v2))) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v2)))) (list (vv '(\"_F\" \"L1\" \"_C\" \"\")) (vv '(\"_F\" \"L2\" \"_X\" \"\")) (vv '(\"_F\" \"L3\" \"\" \"\")) (vv '(\"_F\" \"0\" \"_C\" \"\")) (vv '(\"_F\" \"L2\" \"_A\" \"_T\" \"L2\" \"_C\" \"\")) (vv '(\"_F\" \"NOLAYER\" \"_C\" \"\")) (progn (command \"_.PSPACE\") (entmod (vl-remove-if '(lambda (p) (= 331 (car p))) (entget v1))) (fz v1))))"
                   "((0 nil (\"L1\")) (0 (\"L2\") (\"L1\")) (0 (\"L2\") (\"L1\" \"L3\")) (0 (\"L2\") (\"0\" \"L1\" \"L3\")) (0 (\"L2\") (\"0\" \"L1\" \"L3\")) (1 (\"L2\") (\"0\" \"L1\" \"L3\")) (\"L2\"))"
                   "((0 NIL (\"L1\")) (0 (\"L2\") (\"L1\")) (0 (\"L2\") (\"L1\" \"L3\")) (0 (\"L2\") (\"L1\" \"L3\" \"0\")) (0 (\"L2\") (\"L1\" \"L3\" \"0\")) (1 (\"L2\") (\"L1\" \"L3\" \"0\")) (\"L2\"))")
                  ;; LAYVPI, with Undo
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (foreach n '(\"L1\" \"L2\" \"L3\" \"M2\") (ly n)) (setq l1 (ln 0.0 0.0 \"L1\") l2 (ln 0.0 10.0 \"L2\") l3 (ln 0.0 20.0 \"L3\")) (setvar \"CTAB\" (car (layoutlist))) (setq v1 (ssname (ssget \"_X\" (list '(0 . \"VIEWPORT\") (cons 410 (getvar \"CTAB\")) '(-4 . \"/=\") '(69 . 1))) 0)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (defun fz (v) (mapcar '(lambda (p) (cdr (assoc 2 (entget (cdr p))))) (vl-remove-if-not '(lambda (p) (and (= 331 (car p)) (= \"LAYER\" (cdr (assoc 0 (entget (cdr p))))))) (entget v)))) (defun f70 (n) (cdr (assoc 70 (tblsearch \"LAYER\" n)))) (defun vv (toks) (list (do1 (cons \"_.VPLAYER\" toks)) (fz v1) (fz v2))) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v2)))) (list (do1 (list \"_.LAYVPI\" (list l1 '(1.0 0.0 0.0)) \"\")) (fz v1) (fz v2) (do1 (list \"_.LAYVPI\" (list l2 '(1.0 10.0 0.0)) (list l3 '(1.0 20.0 0.0)) \"_U\" \"\")) (fz v1) (fz v2)))"
                   "(0 (\"L1\") nil 0 (\"L1\" \"L2\") nil)"
                   "(0 (\"L1\") NIL 0 (\"L1\" \"L2\") NIL)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test purge-of-more-kinds
  ;; probes/sunset/probe-more-commands-4.lsp and -5.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; Zero, Empty, All
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun kinds (/ s i r) (if (setq s (ssget \"_X\" '((8 . \"M1\")))) (repeat (setq i (sslength s)) (setq i (1- i) r (cons (cdr (assoc 0 (entget (ssname s i)))) r)))) (acad_strlsort r)) (defun m (l) (entmake (append l '((8 . \"M1\") (10 1.0 1.0 0.0))))) (m '((0 . \"LINE\") (11 1.0 1.0 0.0))) (m '((0 . \"LINE\") (11 2.0 1.0 0.0))) (m '((0 . \"POINT\"))) (m '((0 . \"ARC\") (40 . 1.0) (50 . 1.0) (51 . 1.0))) (m '((0 . \"TEXT\") (40 . 2.5) (1 . \"\"))) (m '((0 . \"TEXT\") (40 . 2.5) (1 . \"  \"))) (list (do1 '(\"_.-PURGE\" \"_Z\")) (kinds) (do1 '(\"_.-PURGE\" \"_E\")) (kinds)))"
                   "(0 (\"LINE\" \"POINT\" \"TEXT\" \"TEXT\") 0 (\"LINE\" \"POINT\"))"
                   "(0 (\"LINE\" \"POINT\" \"TEXT\" \"TEXT\") 0 (\"LINE\" \"POINT\"))")
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun kinds (/ s i r) (if (setq s (ssget \"_X\" '((8 . \"M1\")))) (repeat (setq i (sslength s)) (setq i (1- i) r (cons (cdr (assoc 0 (entget (ssname s i)))) r)))) (acad_strlsort r)) (defun m (l) (entmake (append l '((8 . \"M1\") (10 1.0 1.0 0.0))))) (m '((0 . \"LINE\") (11 1.0 1.0 0.0))) (m '((0 . \"LINE\") (11 2.0 1.0 0.0))) (m '((0 . \"POINT\"))) (m '((0 . \"ARC\") (40 . 1.0) (50 . 1.0) (51 . 1.0))) (m '((0 . \"TEXT\") (40 . 2.5) (1 . \"\"))) (m '((0 . \"TEXT\") (40 . 2.5) (1 . \"  \"))) (list (do1 '(\"_.-PURGE\" \"_A\" \"*\" \"_N\")) (kinds)))"
                   "(0 (\"LINE\" \"POINT\"))"
                   "(0 (\"LINE\" \"POINT\"))")
                  ;; applications: a pattern, and those with data; All leaves them
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun apn (/ d r) (setq d (tblnext \"APPID\" T)) (while d (if (wcmatch (cdr (assoc 2 d)) \"PQ*\") (setq r (cons (cdr (assoc 2 d)) r))) (setq d (tblnext \"APPID\"))) (acad_strlsort r)) (foreach n '(\"PQ1\" \"PQ2\" \"PQ3\") (regapp n)) (setq x1 (ln 0.0 20.0 \"0\")) (entmod (append (entget x1) '((-3 (\"PQ1\" (1000 . \"s\")))))) (list (do1 '(\"_.-PURGE\" \"_A\" \"*\" \"_N\")) (apn) (do1 '(\"_.-PURGE\" \"_R\" \"*2\" \"_N\")) (apn) (do1 '(\"_.-PURGE\" \"_R\" \"*\" \"_N\")) (apn)))"
                   "(0 (\"PQ1\" \"PQ2\" \"PQ3\") 0 (\"PQ1\" \"PQ3\") 0 (\"PQ1\"))"
                   "(0 (\"PQ1\" \"PQ2\" \"PQ3\") 0 (\"PQ1\" \"PQ3\") 0 (\"PQ1\"))")
                  ;; groups and multiline styles that are not used
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (setq g1 (ln 0.0 21.0 \"0\")) (command \"_.-GROUP\" \"_C\" \"GG1\" \"\" g1 \"\") (setq g2 (ln 0.0 22.0 \"0\")) (command \"_.-GROUP\" \"_C\" \"GG2\" \"\" g2 \"\") (entdel g2) (dictadd (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_MLINESTYLE\"))) \"MS3\" (entmakex '((0 . \"MLINESTYLE\") (100 . \"AcDbMlineStyle\") (2 . \"MS3\") (70 . 0) (3 . \"\") (62 . 256) (51 . 1.5707963) (52 . 1.5707963) (71 . 2) (49 . 0.5) (62 . 256) (6 . \"BYLAYER\") (49 . -0.5) (62 . 256) (6 . \"BYLAYER\")))) (list (do1 '(\"_.-PURGE\" \"_G\" \"*\" \"_N\")) (dn \"ACAD_GROUP\") (do1 '(\"_.-PURGE\" \"_MLINESTYLES\" \"MS3\" \"_N\")) (dn \"ACAD_MLINESTYLE\")))"
                   "(0 (\"GG1\") 0 (\"Standard\"))"
                   "(0 (\"GG1\") 0 (\"Standard\"))")
                  ;; the blocks of erased dimensions
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun bn (/ d r) (setq d (tblnext \"BLOCK\" T)) (while d (setq r (cons (cdr (assoc 2 d)) r) d (tblnext \"BLOCK\"))) (acad_strlsort r)) (command \"_.DIMLINEAR\" '(0.0 0.0) '(50.0 0.0) '(25.0 20.0)) (setq d1 (entlast)) (command \"_.DIMLINEAR\" '(0.0 0.0) '(50.0 0.0) '(25.0 30.0)) (entdel d1) (list (do1 '(\"_.-PURGE\" \"_B\" \"*\" \"_N\")) (bn) (do1 '(\"_.-PURGE\" \"_A\" \"*\" \"_N\")) (bn)))"
                   "(0 (\"*D2\" \"PB\") 0 (\"*D2\" \"PB\"))"
                   "(0 (\"*D1\" \"*D2\" \"PB\") 0 (\"*D2\" \"PB\"))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test hatch-with-a-drawn-boundary
  ;; probes/sunset/probe-more-commands-4.lsp and -5.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; not retained; retained; an arc; an island
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun h1 (/ e) (setq e (entget (entlast))) (list (cdr (assoc 0 e)) (mapcar '(lambda (p) (if (listp (cdr p)) (cons (car p) (mapcar 'fix (cdr p))) p)) (vl-remove-if-not '(lambda (p) (member (car p) '(71 91 92 93 97 72 73 10 11))) e)) (if (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) (sslength (ssget \"_X\" '((0 . \"LWPOLYLINE\"))))))) (do1 '(\"_.-HATCH\" \"_P\" \"_S\" \"_W\" \"_N\" (60.0 0.0) (70.0 0.0) (70.0 5.0) \"_C\" \"\" \"\")) (h1))"
                   "(\"HATCH\" ((10 0 0 0) (71 . 0) (91 . 1) (92 . 1) (93 . 3) (72 . 1) (10 60 0 0) (11 70 0 0) (72 . 1) (10 70 0 0) (11 70 5 0) (72 . 1) (10 70 5 0) (11 60 0 0) (97 . 0) (10 0 0 0)) 1)"
                   "(\"POINT\" ((10 1 2 0)) 1)")
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun h1 (/ e) (setq e (entget (entlast))) (list (cdr (assoc 0 e)) (mapcar '(lambda (p) (if (listp (cdr p)) (cons (car p) (mapcar 'fix (cdr p))) p)) (vl-remove-if-not '(lambda (p) (member (car p) '(71 91 92 93 97 72 73 10 11))) e)) (if (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) (sslength (ssget \"_X\" '((0 . \"LWPOLYLINE\"))))))) (do1 '(\"_.-HATCH\" \"_P\" \"_S\" \"_W\" \"_Y\" (60.0 0.0) (70.0 0.0) (70.0 5.0) \"_C\" \"\" \"\")) (h1))"
                   "(\"HATCH\" ((10 0 0 0) (71 . 0) (91 . 1) (92 . 1) (93 . 3) (72 . 1) (10 60 0 0) (11 70 0 0) (72 . 1) (10 70 0 0) (11 70 5 0) (72 . 1) (10 70 5 0) (11 60 0 0) (97 . 0) (10 0 0 0)) 2)"
                   "(\"POINT\" ((10 1 2 0)) 1)")
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun h1 (/ e) (setq e (entget (entlast))) (list (cdr (assoc 0 e)) (mapcar '(lambda (p) (if (listp (cdr p)) (cons (car p) (mapcar 'fix (cdr p))) p)) (vl-remove-if-not '(lambda (p) (member (car p) '(71 91 92 93 97 72 73 10 11))) e)) (if (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) (sslength (ssget \"_X\" '((0 . \"LWPOLYLINE\"))))))) (do1 '(\"_.-HATCH\" \"_P\" \"_S\" \"_W\" \"_N\" (60.0 20.0) (70.0 20.0) \"_A\" (70.0 25.0) \"_L\" (60.0 25.0) \"_C\" \"\" \"\")) (h1))"
                   "(\"HATCH\" ((10 0 0 0) (71 . 0) (91 . 1) (92 . 1) (93 . 4) (72 . 1) (10 60 20 0) (11 70 20 0) (72 . 2) (10 70 22 0) (73 . 1) (72 . 1) (10 70 25 0) (11 60 25 0) (72 . 1) (10 60 25 0) (11 60 20 0) (97 . 0) (10 0 0 0)) 1)"
                   "(\"POINT\" ((10 1 2 0)) 1)")
                  ("(vl-load-com) (defun do1 (toks / r) (command (car toks)) (setq toks (cdr toks)) (while (and toks (= 1 (logand 1 (getvar \"CMDACTIVE\")))) (command (car toks)) (setq toks (cdr toks))) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r) (defun ln (x y lay) (entmakex (list '(0 . \"LINE\") (cons 8 lay) (list 10 x y 0.0) (list 11 (+ x 5.0) y 0.0)))) (defun ly (n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))) (defun nl (/ s) (if (setq s (ssget \"_X\" '((0 . \"LINE\")))) (sslength s) 0)) (defun dn (key / d) (if (setq d (dictsearch (namedobjdict) key)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 3 (car p))) d)))) (progn (defun h1 (/ e) (setq e (entget (entlast))) (list (cdr (assoc 0 e)) (mapcar '(lambda (p) (if (listp (cdr p)) (cons (car p) (mapcar 'fix (cdr p))) p)) (vl-remove-if-not '(lambda (p) (member (car p) '(71 91 92 93 97 72 73 10 11))) e)) (if (ssget \"_X\" '((0 . \"LWPOLYLINE\"))) (sslength (ssget \"_X\" '((0 . \"LWPOLYLINE\"))))))) (do1 '(\"_.-HATCH\" \"_P\" \"_S\" \"_W\" \"_N\" (60.0 30.0) (70.0 30.0) (70.0 40.0) (60.0 40.0) \"_C\" (62.0 32.0) (64.0 32.0) (64.0 34.0) \"_C\" \"\" \"\")) (h1))"
                   "(\"HATCH\" ((10 0 0 0) (71 . 0) (91 . 2) (92 . 1) (93 . 4) (72 . 1) (10 60 30 0) (11 70 30 0) (72 . 1) (10 70 30 0) (11 70 40 0) (72 . 1) (10 70 40 0) (11 60 40 0) (72 . 1) (10 60 40 0) (11 60 30 0) (97 . 0) (92 . 16) (93 . 3) (72 . 1) (10 62 32 0) (11 64 32 0) (72 . 1) (10 64 32 0) (11 64 34 0) (72 . 1) (10 64 34 0) (11 62 32 0) (97 . 0) (10 0 0 0)) 1)"
                   "(\"POINT\" ((10 1 2 0)) 1)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test trim-and-break-old-polylines
  ;; probes/sunset/probe-trim-extend-4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; trimmed at the end, in the middle, closed, in a bulge; extended
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li 5.0 -2.0 5.0 2.0) a (po 0 pp)) (command \"_.TRIM\" b \"\" (at a 1.0 0.0) \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li 5.0 -2.0 5.0 9.0) a (po 0 pp)) (command \"_.TRIM\" b \"\" (at a 10.0 3.0) \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 0.0 0.0) (70 . 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 0.0 0.0) (70 . 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li 5.0 -2.0 5.0 9.0) a (po 1 pp)) (command \"_.TRIM\" b \"\" (at a 10.0 3.0) \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 0.0 0.0) (70 . 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 5.0 0.0 0.0) (70 . 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li 5.0 -9.0 5.0 9.0) a (po 0 '((0.0 0.0 0.0 1.0) (10.0 0.0 0.0) (20.0 0.0 0.0)))) (command \"_.TRIM\" b \"\" (at a 15.0 0.0) \"\") (ne '(10 42)))"
                   "((\"LINE\" (10 5.0 -9.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (42 . 0.414)) (\"VERTEX\" (10 5.0 -5.0 0.0) (42 . 0.0)))"
                   "((\"LINE\" (10 5.0 -9.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (42 . 0.414)) (\"VERTEX\" (10 5.0 -5.0 0.0) (42 . 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li -5.0 -2.0 -5.0 9.0) a (po 0 pp)) (command \"_.EXTEND\" b \"\" (at a 1.0 0.0) \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 -5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 -5.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))"
                   "((\"LINE\" (10 -5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 -5.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))")
                  ;; in space; broken; Undo in the command
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li 5.0 -2.0 5.0 2.0) c (li 8.0 3.0 12.0 3.0) a (po 8 p3)) (command \"_.TRIM\" b c \"\" (at a 10.0 1.0) \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"LINE\" (10 8.0 3.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 32.0)) (\"VERTEX\" (10 5.0 0.0 2.0) (70 . 32.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 10.0 3.0 6.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 6.0 8.0) (70 . 32.0)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"LINE\" (10 8.0 3.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 32.0)) (\"VERTEX\" (10 5.0 0.0 2.0) (70 . 32.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 10.0 3.0 6.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 6.0 8.0) (70 . 32.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li -5.0 -2.0 -5.0 9.0) a (po 8 p3)) (command \"_.EXTEND\" b \"\" (at a 1.0 0.0) \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 -5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 -5.0 0.0 -2.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 0.0 4.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 6.0 8.0) (70 . 32.0)))"
                   "((\"LINE\" (10 -5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 -5.0 0.0 -2.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 0.0 4.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 6.0 8.0) (70 . 32.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq a (po 1 pp)) (command \"_.BREAK\" (at a 2.0 0.0) '(6.0 0.0)) (ne '(10 70)))"
                   "((\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 2.0 0.0 0.0) (70 . 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 6.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)))"
                   "((\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 6.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 2.0 0.0 0.0) (70 . 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq a (po 8 p3)) (command \"_.BREAK\" (at a 2.0 0.0) '(6.0 0.0)) (ne '(10 70)))"
                   "((\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 32.0)) (\"VERTEX\" (10 2.0 0.0 0.8) (70 . 32.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 6.0 0.0 2.4) (70 . 32.0)) (\"VERTEX\" (10 10.0 0.0 4.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 6.0 8.0) (70 . 32.0)))"
                   "((\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 32.0)) (\"VERTEX\" (10 2.0 0.0 0.8) (70 . 32.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 8.0)) (\"VERTEX\" (10 6.0 0.0 2.4) (70 . 32.0)) (\"VERTEX\" (10 10.0 0.0 4.0) (70 . 32.0)) (\"VERTEX\" (10 10.0 6.0 8.0) (70 . 32.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun po (f vs) (entmake (list '(0 . \"POLYLINE\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 f))) (foreach v vs (entmake (append (list '(0 . \"VERTEX\") (list 10 (car v) (cadr v) (caddr v))) (if (cadddr v) (list (cons 42 (cadddr v)))) (if (= 8 (logand 8 f)) '((70 . 32)))))) (entmake '((0 . \"SEQEND\"))) (entlast)) (setq pp '((0.0 0.0 0.0) (10.0 0.0 0.0) (10.0 6.0 0.0) (0.0 6.0 0.0)) p3 '((0.0 0.0 0.0) (10.0 0.0 4.0) (10.0 6.0 8.0))) (setq b (li 5.0 -2.0 5.0 9.0) a (po 1 pp)) (command \"_.TRIM\" b \"\" (at a 10.0 3.0) \"_U\" \"\") (ne '(10 70)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 1.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))"
                   "((\"LINE\" (10 5.0 -2.0 0.0)) (\"POLYLINE\" (10 0.0 0.0 0.0) (70 . 1.0)) (\"VERTEX\" (10 0.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 0.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 10.0 6.0 0.0) (70 . 0.0)) (\"VERTEX\" (10 0.0 6.0 0.0) (70 . 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test trim-and-break-splines
  ;; probes/sunset/probe-trim-extend-4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; trimmed at the end and in the middle, broken at one point, extended
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun sp () (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbSpline\") (210 0.0 0.0 1.0) (70 . 8) (71 . 3) (72 . 10) (73 . 6) (74 . 0) (42 . 1.0e-9) (43 . 1.0e-10) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 6.0 6.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))) (setq b (li 7.0 -9.0 7.0 9.0) a (sp)) (command \"_.TRIM\" b \"\" (at a 0.0 0.0) \"\") (ne '(10 40 72 73)))"
                   "((\"LINE\" (10 7.0 -9.0 0.0)) (\"SPLINE\" (72 . 9.0) (73 . 5.0) (40 . 1.352) (40 . 1.352) (40 . 1.352) (40 . 1.352) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 7.0 1.316 0.0) (10 7.736 -0.57 0.0) (10 9.528 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))"
                   "((\"LINE\" (10 7.0 -9.0 0.0)) (\"SPLINE\" (72 . 9.0) (73 . 5.0) (40 . 1.352) (40 . 1.352) (40 . 1.352) (40 . 1.352) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 7.0 1.316 0.0) (10 7.736 -0.57 0.0) (10 9.528 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun sp () (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbSpline\") (210 0.0 0.0 1.0) (70 . 8) (71 . 3) (72 . 10) (73 . 6) (74 . 0) (42 . 1.0e-9) (43 . 1.0e-10) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 6.0 6.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))) (setq b (li 5.0 -9.0 5.0 9.0) c (li 10.0 -9.0 10.0 9.0) a (sp)) (command \"_.TRIM\" b c \"\" (at a 7.5 0.0) \"\") (ne '(10 40 72 73)))"
                   "((\"LINE\" (10 5.0 -9.0 0.0)) (\"LINE\" (10 10.0 -9.0 0.0)) (\"SPLINE\" (72 . 8.0) (73 . 4.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.81) (40 . 0.81) (40 . 0.81) (40 . 0.81) (10 0.0 0.0 0.0) (10 2.429 4.857 0.0) (10 3.874 5.782 0.0) (10 5.0 4.897 0.0)) (\"SPLINE\" (72 . 8.0) (73 . 4.0) (40 . 2.19) (40 . 2.19) (40 . 2.19) (40 . 2.19) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 10.0 -4.897 0.0) (10 11.126 -5.782 0.0) (10 12.571 -4.857 0.0) (10 15.0 0.0 0.0)))"
                   "((\"LINE\" (10 5.0 -9.0 0.0)) (\"LINE\" (10 10.0 -9.0 0.0)) (\"SPLINE\" (72 . 8.0) (73 . 4.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.81) (40 . 0.81) (40 . 0.81) (40 . 0.81) (10 0.0 0.0 0.0) (10 2.429 4.857 0.0) (10 3.874 5.782 0.0) (10 5.0 4.897 0.0)) (\"SPLINE\" (72 . 8.0) (73 . 4.0) (40 . 2.19) (40 . 2.19) (40 . 2.19) (40 . 2.19) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 10.0 -4.897 0.0) (10 11.126 -5.782 0.0) (10 12.571 -4.857 0.0) (10 15.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun sp () (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbSpline\") (210 0.0 0.0 1.0) (70 . 8) (71 . 3) (72 . 10) (73 . 6) (74 . 0) (42 . 1.0e-9) (43 . 1.0e-10) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 6.0 6.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))) (setq a (sp)) (command \"_.BREAK\" (at a 5.75 4.0) '(5.75 4.0)) (ne '(10 40 72 73)))"
                   "((\"SPLINE\" (72 . 8.0) (73 . 4.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 4.5 6.0 0.0) (10 5.75 4.0 0.0)) (\"SPLINE\" (72 . 9.0) (73 . 5.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 5.75 4.0 0.0) (10 7.0 2.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))"
                   "((\"SPLINE\" (72 . 8.0) (73 . 4.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 4.5 6.0 0.0) (10 5.75 4.0 0.0)) (\"SPLINE\" (72 . 9.0) (73 . 5.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 5.75 4.0 0.0) (10 7.0 2.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun sp () (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbSpline\") (210 0.0 0.0 1.0) (70 . 8) (71 . 3) (72 . 10) (73 . 6) (74 . 0) (42 . 1.0e-9) (43 . 1.0e-10) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 6.0 6.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))) (setq b (li 20.0 -9.0 20.0 90.0) a (sp)) (command \"_.EXTEND\" b \"\" (at a 14.9 -0.2) \"\") (mapcar '(lambda (p) (if (= 10 (car p)) (list (fix (+ 0.5 (cadr p))) (fix (+ 0.5 (caddr p)))) (fix (+ 0.5 (cdr p))))) (gs a '(10 40 72 73))))"
                   "(13 9 0 0 0 0 1 2 3 3 3 3 3 3 3 (0 0) (3 6) (6 6) (9 -5) (12 -5) (15 0) (16 3) (18 7) (20 12))"
                   "(13 9 0 0 0 0 1 2 3 3 3 3 3 3 3 (0 0) (3 6) (6 6) (9 -5) (12 -5) (15 0) (16 3) (18 7) (20 12))")
                  ;; as edges
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun sp () (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbSpline\") (210 0.0 0.0 1.0) (70 . 8) (71 . 3) (72 . 10) (73 . 6) (74 . 0) (42 . 1.0e-9) (43 . 1.0e-10) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 2.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (40 . 3.0) (10 0.0 0.0 0.0) (10 3.0 6.0 0.0) (10 6.0 6.0 0.0) (10 9.0 -6.0 0.0) (10 12.0 -6.0 0.0) (10 15.0 0.0 0.0)))) (setq a (li 0.0 3.0 9.0 3.0) b (sp)) (command \"_.TRIM\" b \"\" (at a 4.0 3.0) \"\") (setq r (vl-remove-if '(lambda (x) (= \"SPLINE\" (car x))) (ne '(10 11)))) (foreach e (list b) (entdel e)) (entdel a) (setq a (li -5.0 3.0 -2.0 3.0) b (sp)) (command \"_.EXTEND\" b \"\" (at a -2.1 3.0) \"\") (list r (gs a '(10 11))))"
                   "(((\"LINE\" (10 0.0 3.0 0.0) (11 1.688 3.0 0.0)) (\"LINE\" (10 6.287 3.0 0.0) (11 9.0 3.0 0.0))) ((10 -5.0 3.0 0.0) (11 1.688 3.0 0.0)))"
                   "(((\"LINE\" (10 0.0 3.0 0.0) (11 1.688 3.0 0.0)) (\"LINE\" (10 6.287 3.0 0.0) (11 9.0 3.0 0.0))) ((10 -5.0 3.0 0.0) (11 1.688 3.0 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test blocks-and-multilines-as-edges
  ;; probes/sunset/probe-trim-extend-4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; a block; turned; extended to; a SOLID
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (entmake '((0 . \"BLOCK\") (2 . \"TRB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 -5.0 0.0) (11 0.0 5.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 2.0))) (entmake '((0 . \"ENDBLK\"))) (defun ib (x sx sy r) (entmakex (list '(0 . \"INSERT\") '(2 . \"TRB\") (list 10 x 0.0 0.0) (cons 41 sx) (cons 42 sy) (cons 43 sx) (cons 50 r)))) (setq a (li -10.0 0.0 10.0 0.0) b (ib 0.0 1.0 1.0 0.0)) (command \"_.TRIM\" b \"\" (at a -5.0 0.0) \"\") (ne '(10 11)))"
                   "((\"LINE\" (10 -2.0 0.0 0.0) (11 10.0 0.0 0.0)) (\"INSERT\" (10 0.0 0.0 0.0)))"
                   "((\"LINE\" (10 -2.0 0.0 0.0) (11 10.0 0.0 0.0)) (\"INSERT\" (10 0.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (entmake '((0 . \"BLOCK\") (2 . \"TRB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 -5.0 0.0) (11 0.0 5.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 2.0))) (entmake '((0 . \"ENDBLK\"))) (defun ib (x sx sy r) (entmakex (list '(0 . \"INSERT\") '(2 . \"TRB\") (list 10 x 0.0 0.0) (cons 41 sx) (cons 42 sy) (cons 43 sx) (cons 50 r)))) (setq a (li -10.0 0.0 10.0 0.0) b (ib 0.0 2.0 2.0 0.3)) (command \"_.TRIM\" b \"\" (at a -1.0 0.0) \"\") (ne '(10 11)))"
                   "((\"LINE\" (10 -10.0 0.0 0.0) (11 -4.0 0.0 0.0)) (\"INSERT\" (10 0.0 0.0 0.0)) (\"LINE\" (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))"
                   "((\"LINE\" (10 -10.0 0.0 0.0) (11 -4.0 0.0 0.0)) (\"INSERT\" (10 0.0 0.0 0.0)) (\"LINE\" (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (entmake '((0 . \"BLOCK\") (2 . \"TRB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 -5.0 0.0) (11 0.0 5.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 2.0))) (entmake '((0 . \"ENDBLK\"))) (defun ib (x sx sy r) (entmakex (list '(0 . \"INSERT\") '(2 . \"TRB\") (list 10 x 0.0 0.0) (cons 41 sx) (cons 42 sy) (cons 43 sx) (cons 50 r)))) (setq a (li -10.0 1.0 -5.0 1.0) b (ib 0.0 1.0 1.0 0.0)) (command \"_.EXTEND\" b \"\" (at a -5.1 1.0) \"\") (ne '(10 11)))"
                   "((\"LINE\" (10 -10.0 1.0 0.0) (11 -1.732 1.0 0.0)) (\"INSERT\" (10 0.0 0.0 0.0)))"
                   "((\"LINE\" (10 -10.0 1.0 0.0) (11 -1.732 1.0 0.0)) (\"INSERT\" (10 0.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (setq a (li -5.0 3.0 15.0 3.0) b (entmakex '((0 . \"SOLID\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0) (12 0.0 6.0 0.0) (13 10.0 6.0 0.0)))) (command \"_.TRIM\" b \"\" (at a -2.0 3.0) \"\") (gs a '(10 11)))"
                   "((10 -5.0 3.0 0.0) (11 15.0 3.0 0.0))"
                   "((10 0.0 3.0 0.0) (11 15.0 3.0 0.0))")
                  ;; an MLINE
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ml () (command \"_.MLINE\" \"_J\" \"_Z\" \"_S\" 2.0 '(0.0 0.0) '(20.0 0.0) \"\") (entlast)) (setq mg '(10 11 12 13 72 74 41)) (setq b (ml) a (li 5.0 -5.0 5.0 5.0)) (command \"_.TRIM\" b \"\" (at a 5.0 0.5) \"\") (cdr (ne '(10 11))))"
                   "((\"LINE\" (10 5.0 -5.0 0.0) (11 5.0 -1.0 0.0)) (\"LINE\" (10 5.0 1.0 0.0) (11 5.0 5.0 0.0)))"
                   "((\"LINE\" (10 5.0 -5.0 0.0) (11 5.0 -1.0 0.0)) (\"LINE\" (10 5.0 1.0 0.0) (11 5.0 5.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ml () (command \"_.MLINE\" \"_J\" \"_Z\" \"_S\" 2.0 '(0.0 0.0) '(20.0 0.0) \"\") (entlast)) (setq mg '(10 11 12 13 72 74 41)) (setq b (ml) a (li 5.0 -8.0 5.0 -5.0)) (command \"_.EXTEND\" b \"\" (at a 5.0 -5.1) \"\") (gs a '(10 11)))"
                   "((10 5.0 -8.0 0.0) (11 5.0 -1.0 0.0))"
                   "((10 5.0 -8.0 0.0) (11 5.0 -1.0 0.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test trim-multilines
  ;; probes/sunset/probe-trim-extend-4.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the start; the middle
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ml () (command \"_.MLINE\" \"_J\" \"_Z\" \"_S\" 2.0 '(0.0 0.0) '(20.0 0.0) \"\") (entlast)) (setq mg '(10 11 12 13 72 74 41)) (setq a (ml) b (li 5.0 -5.0 5.0 5.0)) (command \"_.TRIM\" b \"\" (at a 2.0 1.0) \"\") (gs a mg))"
                   "((72 . 2.0) (10 0.0 0.0 0.0) (11 5.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2.0) (41 . 1.0) (41 . 0.0) (74 . 2.0) (41 . -1.0) (41 . 0.0) (11 20.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2.0) (41 . 1.0) (41 . 0.0) (74 . 2.0) (41 . -1.0) (41 . 0.0))"
                   "((72 . 2.0) (10 5.0 0.0 0.0) (11 5.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 3.0) (41 . 1.0) (41 . 0.0) (41 . 15.0) (74 . 3.0) (41 . -1.0) (41 . 0.0) (41 . 15.0) (11 20.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2.0) (41 . 1.0) (41 . 0.0) (74 . 2.0) (41 . -1.0) (41 . 0.0))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ml () (command \"_.MLINE\" \"_J\" \"_Z\" \"_S\" 2.0 '(0.0 0.0) '(20.0 0.0) \"\") (entlast)) (setq mg '(10 11 12 13 72 74 41)) (setq a (ml) b (li 5.0 -5.0 5.0 5.0) c (li 9.0 -5.0 9.0 5.0)) (command \"_.TRIM\" b c \"\" (at a 7.0 1.0) \"\") (ne mg))"
                   "((\"MLINE\" (72 . 2.0) (10 0.0 0.0 0.0) (11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 3.0) (41 . 1.0) (41 . 0.0) (41 . 5.0) (74 . 3.0) (41 . -1.0) (41 . 0.0) (41 . 5.0) (11 5.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 1.0) (41 . 1.0) (74 . 1.0) (41 . -1.0)) (\"LINE\" (10 5.0 -5.0 0.0) (11 5.0 5.0 0.0)) (\"LINE\" (10 9.0 -5.0 0.0) (11 9.0 5.0 0.0)) (\"MLINE\" (72 . 2.0) (10 0.0 0.0 0.0) (11 9.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2.0) (41 . 1.0) (41 . 0.0) (74 . 2.0) (41 . -1.0) (41 . 0.0) (11 20.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2.0) (41 . 1.0) (41 . 0.0) (74 . 2.0) (41 . -1.0) (41 . 0.0)))"
                   "((\"MLINE\" (72 . 2.0) (10 0.0 0.0 0.0) (11 0.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 3.0) (41 . 1.0) (41 . 0.0) (41 . 5.0) (74 . 3.0) (41 . -1.0) (41 . 0.0) (41 . 5.0) (11 5.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 1.0) (41 . 1.0) (74 . 1.0) (41 . -1.0)) (\"LINE\" (10 5.0 -5.0 0.0) (11 5.0 5.0 0.0)) (\"LINE\" (10 9.0 -5.0 0.0) (11 9.0 5.0 0.0)) (\"MLINE\" (72 . 2.0) (10 9.0 0.0 0.0) (11 9.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 3.0) (41 . 1.0) (41 . 0.0) (41 . 11.0) (74 . 3.0) (41 . -1.0) (41 . 0.0) (41 . 11.0) (11 20.0 0.0 0.0) (12 1.0 0.0 0.0) (13 0.0 1.0 0.0) (74 . 2.0) (41 . 1.0) (41 . 0.0) (74 . 2.0) (41 . -1.0) (41 . 0.0)))")
                  ;; BREAK refuses a block and an MLINE
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (entmake '((0 . \"BLOCK\") (2 . \"TRB\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 -5.0 0.0) (11 0.0 5.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 0.0 0.0 0.0) (40 . 2.0))) (entmake '((0 . \"ENDBLK\"))) (defun ib (x sx sy r) (entmakex (list '(0 . \"INSERT\") '(2 . \"TRB\") (list 10 x 0.0 0.0) (cons 41 sx) (cons 42 sy) (cons 43 sx) (cons 50 r)))) (setq a (ib 0.0 1.0 1.0 0.0)) (command \"_.BREAK\" (at a 0.0 4.0)) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r)"
                   "1"
                   "1")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ml () (command \"_.MLINE\" \"_J\" \"_Z\" \"_S\" 2.0 '(0.0 0.0) '(20.0 0.0) \"\") (entlast)) (setq mg '(10 11 12 13 72 74 41)) (setq a (ml)) (command \"_.BREAK\" (at a 5.0 1.0)) (setq r (logand 1 (getvar \"CMDACTIVE\"))) (if (= 1 r) (command)) r)"
                   "1"
                   "0")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test typed-numbers-and-initget
  ;; probes/sunset/probe-typed-input.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; integers of 16 bits; the bits 1, 2 and 4; keywords; the bit 128
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(getint) '(\"7\") '(\"5\" \"-3\" \"1.5\" \"abc\" \"32767\" \"32768\" \"1e2\" \"\")))"
                   "(5 -3 7 7 32767 7 7 nil)"
                   "(5 -3 7 7 32767 7 7 NIL)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget 7) (getint)) '(\"7\") '(\"\" \"0\" \"-1\" \"3\")))"
                   "(7 7 7 3)"
                   "(7 7 7 3)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget \"Foo LType 3d\") (getint)) '(\"7\") '(\"f\" \"lt\" \"l\" \"x\" \"3\" \"3d\")))"
                   "(\"Foo\" \"LType\" \"LType\" 7 3 \"3d\")"
                   "(\"Foo\" \"LType\" \"LType\" 7 3 \"3d\")")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget 128) (getint)) '(\"7\") '(\"abc\" \"1.5\" \"3\" \"\")))"
                   "(\"abc\" \"1.5\" 3 nil)"
                   "(\"abc\" \"1.5\" 3 NIL)")
                  ;; reals: fractions, feet and inches
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(getreal) '(\"7\") '(\"1/2\" \"1-1/2\" \"1'6\\\"\" \".5\" \"1e2\" \"1d\" \"1,2\")))"
                   "(0.5 1.5 7.0 0.5 100.0 7.0 7.0)"
                   "(0.5 1.5 18.0 0.5 100.0 7.0 7.0)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (setvar \"LUNITS\" 4) (ty '(getdist) '(\"7\") '(\"1'6\\\"\" \"1-1/2\" \"-5\"))))"
                   "(18.0 1.5 -5.0)"
                   "(18.0 1.5 -5.0)")
                  ;; distances: two points, one from the base, the bit 64, RETURN for the second
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (append (ty '(getdist) '(\"4,5\" \"7\") '(\"1,1\")) (ty '(getdist '(1.0 1.0 0.0)) '(\"7\") '(\"4,5\" \"@3,4\" \"4,5,12\"))))"
                   "(5.0 5.0 5.0 13.0)"
                   "(5.0 5.0 5.0 13.0)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (append (ty '(progn (initget 64) (getdist)) '(\"4,5,12\" \"7\") '(\"1,1\")) (ty '(getdist) '(\"\" \"7\") '(\"1,1\")) (ty '(progn (initget \"Foo\") (getdist)) '(\"f\" \"7\") '(\"1,1\"))))"
                   "(7.0 nil \"Foo\")"
                   "(5.0 NIL \"Foo\")")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test typed-angles
  ;; probes/sunset/probe-typed-input.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; in the units of AUNITS or its own; of a surveyor
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(getangle) '(\"7\") '(\"45\" \"-45\" \"400\" \"1.5r\" \"50g\" \"1d30'36\\\"\" \"90d\" \"<45\" \"N45E\" \"W\" \"abc\")))"
                   "(0.785 5.498 0.698 1.5 0.785 0.026 1.571 0.785 0.785 3.142 0.122)"
                   "(0.785 5.498 0.698 1.5 0.785 0.026 1.571 0.785 0.785 3.142 0.122)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (mapcar '(lambda (u) (setvar \"AUNITS\" u) (ty '(getangle) '(\"1\") '(\"45\" \"45d\" \"N45E\"))) '(2 3)))"
                   "((0.707 0.785 0.864) (1.018 0.785 1.0))"
                   "((0.707 0.785 0.785) (1.018 0.785 0.785))")
                  ;; ANGBASE and ANGDIR, for GETANGLE and GETORIENT
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (setvar \"ANGBASE\" (/ pi 2)) (list (ty '(getangle '(1.0 1.0)) '(\"7\") '(\"45\" \"1,5\" \"5,1\" \"N\")) (ty '(getorient '(1.0 1.0)) '(\"7\") '(\"45\" \"1,5\" \"5,1\" \"N\")))))"
                   "((0.785 0.0 4.712 1.571) (2.356 1.571 0.0 3.142))"
                   "((0.785 0.0 4.712 1.571) (2.356 1.571 0.0 3.142))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (setvar \"ANGBASE\" (/ pi 2)) (setvar \"ANGDIR\" 1) (list (ty '(getangle '(1.0 1.0)) '(\"7\") '(\"45\" \"0\" \"5,1\")) (ty '(getorient '(1.0 1.0)) '(\"7\") '(\"45\" \"0\" \"5,1\")))))"
                   "((5.498 0.0 4.712) (0.785 1.571 0.0))"
                   "((5.498 6.283 4.712) (0.785 1.571 0.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test typed-points
  ;; probes/sunset/probe-typed-input.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; relative, polar, spherical, cylindrical; from the base
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(getpoint) '(\"7,8,9\") '(\"1,2\" \"@1,2,3\" \"@\" \"@5<90\" \"5<30<60\" \"5<30,4\" \"1/2,3\" \"1,2,3,4\" \"1,\")))"
                   "((1.0 2.0 0.0) (11.0 22.0 3.0) (10.0 20.0 0.0) (10.0 25.0 0.0) (2.165 1.25 4.33) (4.33 2.5 4.0) (0.5 3.0 0.0) (7.0 8.0 9.0) (7.0 8.0 9.0))"
                   "((1.0 2.0 0.0) (11.0 22.0 3.0) (10.0 20.0 0.0) (10.0 25.0 0.0) (2.165 1.25 4.33) (4.33 2.5 4.0) (0.5 3.0 0.0) (7.0 8.0 9.0) (7.0 8.0 9.0))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(getpoint '(1.0 1.0 5.0)) '(\"7,8,9\") '(\"1,2\" \"@1,2\" \"@\")))"
                   "((1.0 2.0 0.0) (2.0 3.0 5.0) (1.0 1.0 5.0))"
                   "((1.0 2.0 0.0) (2.0 3.0 5.0) (1.0 1.0 5.0))")
                  ;; the elevation; a UCS; the limits
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (setvar \"ELEVATION\" 4.0) (ty '(getpoint) '(\"7,8,9\") '(\"1,2\" \"5<30\" \"*1,2\" \"@1,2\"))))"
                   "((1.0 2.0 4.0) (4.33 2.5 0.0) (1.0 2.0 0.0) (11.0 22.0 0.0))"
                   "((1.0 2.0 4.0) (4.33 2.5 4.0) (1.0 2.0 4.0) (11.0 22.0 0.0))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (command \"_.UCS\" \"_O\" \"10,20,0\") (command \"_.UCS\" \"_Z\" 90) (ty '(getpoint) '(\"7,8,9\") '(\"1,2\" \"*1,2\" \"@1,2\" \"@*1,2\"))))"
                   "((1.0 2.0 0.0) (-18.0 9.0 0.0) (11.0 22.0 0.0) (12.0 19.0 0.0))"
                   "((1.0 2.0 0.0) (-18.0 9.0 0.0) (11.0 22.0 0.0) (7.0 8.0 9.0))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (setvar \"LIMMIN\" '(0.0 0.0)) (setvar \"LIMMAX\" '(50.0 50.0)) (setvar \"LIMCHECK\" 1) (append (ty '(getpoint) '(\"7,8,9\") '(\"60,60\" \"40,40\")) (ty '(progn (initget 8) (getpoint)) '(\"7,8,9\") '(\"60,60\")))))"
                   "((7.0 8.0 9.0) (40.0 40.0 0.0) (60.0 60.0 0.0))"
                   "((7.0 8.0 9.0) (40.0 40.0 0.0) (60.0 60.0 0.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test typed-keywords
  ;; probes/sunset/probe-typed-input.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; abbreviations
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget \"Foo BAr LType A100 2D eXit\") (getkword)) '(\"foo\") '(\"f\" \"_fo\" \"b\" \"ba\" \"food\" \"a\" \"a1\" \"2\" \"2d\" \"x\" \"e\" \"ex\" \"exi\" \"\")))"
                   "(\"Foo\" \"Foo\" \"BAr\" \"BAr\" \"Foo\" \"A100\" \"A100\" \"2D\" \"2D\" \"eXit\" \"Foo\" \"eXit\" \"eXit\" nil)"
                   "(\"Foo\" \"Foo\" \"BAr\" \"BAr\" \"Foo\" \"A100\" \"A100\" \"2D\" \"2D\" \"eXit\" \"Foo\" \"eXit\" \"Foo\" NIL)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (mapcar '(lambda (w) (ty (list 'progn (list 'initget (strcat w \" Zz\")) '(getkword)) '(\"zz\") '(\"f\" \"fo\" \"foo\" \"foob\" \"fooba\" \"foobar\" \"fb\"))) '(\"FOOBAR\" \"FOObar\" \"FOOBAR,FO\" \"FOOBAR,FB\")))"
                   "((\"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"Zz\") (\"FOObar\" \"FOObar\" \"FOObar\" \"FOObar\" \"FOObar\" \"FOObar\" \"Zz\") (\"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"Zz\") (\"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"Zz\"))"
                   "((\"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"Zz\") (\"FOObar\" \"FOObar\" \"FOObar\" \"FOObar\" \"FOObar\" \"FOObar\" \"Zz\") (\"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"FOOBAR\" \"Zz\") (\"FOOBAR\" \"Zz\" \"Zz\" \"Zz\" \"Zz\" \"FOOBAR\" \"FOOBAR\"))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget \"LAyer LINETYPE Line Zz\") (getkword)) '(\"zz\") '(\"l\" \"li\" \"line\" \"linet\" \"la\")))"
                   "(\"Line\" \"Line\" \"Line\" \"LINETYPE\" \"LAyer\")"
                   "(\"Line\" \"Line\" \"Line\" \"LINETYPE\" \"LAyer\")")
                  ;; in two languages; used once; without keywords
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget \"Rouge Vert _Red Green\") (getkword)) '(\"rouge\") '(\"r\" \"_r\" \"green\" \"_green\" \"v\")))"
                   "(\"Red\" \"Red\" \"Red\" \"Green\" \"Green\")"
                   "(\"Red\" \"Red\" \"Red\" \"Green\" \"Green\")")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(progn (initget 1 \"Foo\") (list (getkword) (getint))) '(\"\" \"3\") '(\"foo\")))"
                   "((\"Foo\" nil))"
                   "((\"Foo\" NIL))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (ty '(getkword) '(\"\") '(\"x\")))"
                   "(nil)"
                   "(NIL)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test nested-picks
  ;; probes/sunset/probe-typed-input.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the part of a block, its matrix and the inserts; an attribute; the vertex of an old polyline
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (entmake '((0 . \"BLOCK\") (2 . \"TIIN\") (70 . 0) (10 1.0 1.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 1.0 1.0 0.0) (11 5.0 1.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 3.0 4.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"BLOCK\") (2 . \"TIOUT\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 10.0 0.0 0.0) (41 . 2.0) (42 . 2.0) (43 . 2.0) (50 . 1.5707963267948966))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 100.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 100.0 20.0 0.0) (41 . 2.0) (42 . 3.0) (43 . 1.0) (50 . 0.0))) (entmake '((0 . \"INSERT\") (66 . 1) (2 . \"TIOUT\") (10 100.0 50.0 0.0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 100.0 52.0 0.0) (40 . 1.0) (1 . \"HHH\") (2 . \"TAG\") (70 . 0))) (entmake '((0 . \"SEQEND\"))) (entmake '((0 . \"INSERT\") (100 . \"AcDbEntity\") (100 . \"AcDbMInsertBlock\") (2 . \"TIIN\") (10 200.0 0.0 0.0) (70 . 2) (71 . 2) (44 . 10.0) (45 . 10.0))) (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 200.0 50.0) (10 210.0 50.0) (10 210.0 60.0))) (entmake '((0 . \"POLYLINE\") (66 . 1) (70 . 0) (10 0.0 0.0 0.0))) (foreach p '((230.0 50.0 0.0) (240.0 50.0 0.0) (240.0 60.0 0.0)) (entmake (list '(0 . \"VERTEX\") (cons 10 p)))) (entmake '((0 . \"SEQEND\"))) (mapcar '(lambda (p) (rv (nentselp p))) '((102.0 0.0) (104.0 20.0) (106.0 29.0) (110.0 54.0) (100.5 52.5) (212.0 10.0) (240.0 55.0) (205.0 50.0) (150.0 70.0)))))"
                   "((\"LINE\" (102.0 0.0 0.0) ((1.0 0.0 0.0 99.0) (0.0 1.0 0.0 -1.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"LINE\" (104.0 20.0 0.0) ((2.0 0.0 0.0 98.0) (0.0 3.0 0.0 17.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"CIRCLE\" (106.0 29.0 0.0) ((2.0 0.0 0.0 98.0) (0.0 3.0 0.0 17.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"LINE\" (110.0 54.0 0.0) ((0.0 -2.0 0.0 112.0) (2.0 0.0 0.0 48.0) (0.0 0.0 2.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\" \"INSERT\")) (\"ATTRIB\" (100.5 52.5 0.0)) (\"LINE\" (212.0 10.0 0.0) ((1.0 0.0 0.0 199.0) (0.0 1.0 0.0 -1.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"VERTEX\" (240.0 55.0 0.0)) (\"LWPOLYLINE\" (205.0 50.0 0.0)) nil)"
                   "((\"LINE\" (102.0 0.0 0.0) ((1.0 0.0 0.0 99.0) (0.0 1.0 0.0 -1.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"LINE\" (104.0 20.0 0.0) ((2.0 0.0 0.0 98.0) (0.0 3.0 0.0 17.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"CIRCLE\" (106.0 29.0 0.0) ((2.0 0.0 0.0 98.0) (0.0 3.0 0.0 17.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"LINE\" (110.0 54.0 0.0) ((0.0 -2.0 0.0 112.0) (2.0 0.0 0.0 48.0) (0.0 0.0 2.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\" \"INSERT\")) (\"ATTRIB\" (100.5 52.5 0.0)) (\"LINE\" (212.0 10.0 0.0) ((1.0 0.0 0.0 199.0) (0.0 1.0 0.0 -1.0) (0.0 0.0 1.0 0.0) (0.0 0.0 0.0 1.0)) (\"INSERT\")) (\"VERTEX\" (240.0 55.0 0.0)) (\"LWPOLYLINE\" (205.0 50.0 0.0)) NIL)")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (entmake '((0 . \"BLOCK\") (2 . \"TIIN\") (70 . 0) (10 1.0 1.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 1.0 1.0 0.0) (11 5.0 1.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 3.0 4.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"BLOCK\") (2 . \"TIOUT\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 10.0 0.0 0.0) (41 . 2.0) (42 . 2.0) (43 . 2.0) (50 . 1.5707963267948966))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 100.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 100.0 20.0 0.0) (41 . 2.0) (42 . 3.0) (43 . 1.0) (50 . 0.0))) (entmake '((0 . \"INSERT\") (66 . 1) (2 . \"TIOUT\") (10 100.0 50.0 0.0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 100.0 52.0 0.0) (40 . 1.0) (1 . \"HHH\") (2 . \"TAG\") (70 . 0))) (entmake '((0 . \"SEQEND\"))) (entmake '((0 . \"INSERT\") (100 . \"AcDbEntity\") (100 . \"AcDbMInsertBlock\") (2 . \"TIIN\") (10 200.0 0.0 0.0) (70 . 2) (71 . 2) (44 . 10.0) (45 . 10.0))) (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 200.0 50.0) (10 210.0 50.0) (10 210.0 60.0))) (entmake '((0 . \"POLYLINE\") (66 . 1) (70 . 0) (10 0.0 0.0 0.0))) (foreach p '((230.0 50.0 0.0) (240.0 50.0 0.0) (240.0 60.0 0.0)) (entmake (list '(0 . \"VERTEX\") (cons 10 p)))) (entmake '((0 . \"SEQEND\"))) (ty '(nentsel) '(\"102,0\") '(\"110,54\" \"240,55\" \"150,70\" \"\"))))"
                   "((\"LINE\" (110.0 54.0 0.0) ((0.0 2.0 0.0) (-2.0 0.0 0.0) (0.0 0.0 2.0) (112.0 48.0 0.0)) (\"INSERT\" \"INSERT\")) (\"VERTEX\" (240.0 55.0 0.0)) (nil 7) (nil 52))"
                   "((\"LINE\" (110.0 54.0 0.0) ((0.0 2.0 0.0) (-2.0 0.0 0.0) (0.0 0.0 2.0) (112.0 48.0 0.0)) (\"INSERT\" \"INSERT\")) (\"VERTEX\" (240.0 55.0 0.0)) (NIL 7) (NIL 52))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun rv (x) (cond ((= 'REAL (type x)) (rd x)) ((= 'ENAME (type x)) (cdr (assoc 0 (entget x)))) ((and (listp x) x) (mapcar 'rv x)) (T x))) (defun c:tyc (/ s) (setq tyl nil) (setvar \"ERRNO\" 0) (setq tyr (eval tyf) tye (getvar \"ERRNO\")) (while (/= \"TYE\" (setq s (strcase (getstring)))) (setq tyl (cons s tyl))) (princ)) (vlax-add-cmd \"TYC\" 'c:tyc) (defun ty (f sure ts) (mapcar '(lambda (k) (setvar \"LASTPOINT\" '(10.0 20.0 0.0)) (setq tyf f tyr 'none) (apply 'command (append (list \"TYC\" k) sure (list \"TYE\"))) (if (/= 0 tye) (list (rv tyr) tye) (rv tyr))) ts)) (progn (entmake '((0 . \"BLOCK\") (2 . \"TIIN\") (70 . 0) (10 1.0 1.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 1.0 1.0 0.0) (11 5.0 1.0 0.0))) (entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 3.0 4.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"BLOCK\") (2 . \"TIOUT\") (70 . 2) (10 0.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 10.0 0.0 0.0) (41 . 2.0) (42 . 2.0) (43 . 2.0) (50 . 1.5707963267948966))) (entmake '((0 . \"ENDBLK\"))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 100.0 0.0 0.0))) (entmake '((0 . \"INSERT\") (2 . \"TIIN\") (10 100.0 20.0 0.0) (41 . 2.0) (42 . 3.0) (43 . 1.0) (50 . 0.0))) (entmake '((0 . \"INSERT\") (66 . 1) (2 . \"TIOUT\") (10 100.0 50.0 0.0))) (entmake '((0 . \"ATTRIB\") (8 . \"0\") (10 100.0 52.0 0.0) (40 . 1.0) (1 . \"HHH\") (2 . \"TAG\") (70 . 0))) (entmake '((0 . \"SEQEND\"))) (entmake '((0 . \"INSERT\") (100 . \"AcDbEntity\") (100 . \"AcDbMInsertBlock\") (2 . \"TIIN\") (10 200.0 0.0 0.0) (70 . 2) (71 . 2) (44 . 10.0) (45 . 10.0))) (entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 200.0 50.0) (10 210.0 50.0) (10 210.0 60.0))) (entmake '((0 . \"POLYLINE\") (66 . 1) (70 . 0) (10 0.0 0.0 0.0))) (foreach p '((230.0 50.0 0.0) (240.0 50.0 0.0) (240.0 60.0 0.0)) (entmake (list '(0 . \"VERTEX\") (cons 10 p)))) (entmake '((0 . \"SEQEND\"))) (ty '(progn (initget \"Foo\") (entsel)) '(\"102,0\") '(\"104,20\" \"f\" \"x\" \"\"))))"
                   "((\"INSERT\" (104.0 20.0 0.0)) \"Foo\" (\"INSERT\" (102.0 0.0 0.0)) (nil 52))"
                   "((\"INSERT\" (104.0 20.0 0.0)) \"Foo\" (\"INSERT\" (102.0 0.0 0.0)) (NIL 52))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test ucsbase-and-ucsfollow
  ;; probes/sunset/probe-typed-input.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the orthographic ones, and what UCSBASE refuses
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (command \"_.UCS\" \"_O\" \"1,2,0\") (command \"_.UCS\" \"_NA\" \"_S\" \"MINE\") (setvar \"UCSBASE\" \"MINE\") (command \"_.UCS\" \"_G\" \"_L\") (list (rd (getvar \"UCSORG\")) (rd (getvar \"UCSXDIR\")) (vl-catch-all-error-p (vl-catch-all-apply 'setvar '(\"UCSBASE\" \"no\"))) (getvar \"UCSBASE\")))"
                   "((1.0 2.0 0.0) (0.0 -1.0 0.0) T \"MINE\")"
                   "((0.0 0.0 0.0) (0.0 -1.0 0.0) T \"MINE\")")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (setvar \"UCSFOLLOW\" 1) (command \"_.UCS\" \"_Z\" 30) (setq r (rd (getvar \"VIEWTWIST\"))) (command \"_.UCS\" \"_X\" 90) (list r (rd (getvar \"VIEWDIR\"))))"
                   "(5.76 (0.0 0.0 1.0))"
                   "(5.76 (0.0 0.0 1.0))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test trim-of-hatches
  ;; probes/sunset/probe-hatches-frames-overrides.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; one side, the other one, the middle
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (list (tm (list (li 5.0 -3.0 5.0 9.0)) (ha (list (hp 1 nil sq))) '(2.0 3.0)) (tm (list (li 5.0 -3.0 5.0 9.0)) (ha (list (hp 1 nil sq))) '(8.0 3.0)) (tm (list (li 4.0 -3.0 4.0 9.0) (li 6.0 -3.0 6.0 9.0)) (ha (list (hp 1 nil sq))) '(5.0 3.0))))"
                   "(((91 . 1.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 5.0 6.0 0.0) (11 5.0 0.0 0.0) (72 . 1.0) (10 5.0 0.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 5.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 1.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 5.0 0.0 0.0) (11 5.0 6.0 0.0) (72 . 1.0) (10 5.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 0.0 0.0) (72 . 1.0) (10 0.0 0.0 0.0) (11 5.0 0.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 2.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 6.0 6.0 0.0) (11 6.0 0.0 0.0) (72 . 1.0) (10 6.0 0.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 6.0 6.0 0.0) (97 . 0.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 4.0 0.0 0.0) (11 4.0 6.0 0.0) (72 . 1.0) (10 4.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 0.0 0.0) (72 . 1.0) (10 0.0 0.0 0.0) (11 4.0 0.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)))"
                   "(((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 5.0 6.0 0.0) (10 5.0 0.0 0.0) (97 . 0.0) (98 . 0.0)) ((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 5.0 0.0 0.0) (10 5.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (98 . 0.0)) ((91 . 2.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 4.0 0.0 0.0) (10 4.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 6.0 6.0 0.0) (10 6.0 0.0 0.0) (97 . 0.0) (98 . 0.0)))")
                  ;; a hole; a circle, inside and outside
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (tm (list (li 3.0 -3.0 3.0 9.0)) (ha (list (hp 1 nil sq) (hp 16 nil '((2.0 2.0) (4.0 2.0) (4.0 4.0) (2.0 4.0))))) '(1.0 3.0)))"
                   "((91 . 2.0) (92 . 18.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 2.0 2.0 0.0) (10 4.0 2.0 0.0) (10 4.0 4.0 0.0) (10 2.0 4.0 0.0) (97 . 0.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 3.0 6.0 0.0) (11 3.0 0.0 0.0) (72 . 1.0) (10 3.0 0.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 3.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0))"
                   "((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 8.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 3.0 6.0 0.0) (10 3.0 4.0 0.0) (10 4.0 4.0 0.0) (10 4.0 2.0 0.0) (10 3.0 2.0 0.0) (10 3.0 0.0 0.0) (97 . 0.0) (98 . 0.0))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (setq ci (entmakex '((0 . \"CIRCLE\") (10 5.0 3.0 0.0) (40 . 2.0)))) (list (tm (list ci) (ha (list (hp 1 nil sq))) '(5.0 3.0)) (tm (list ci) (ha (list (hp 1 nil sq))) '(1.0 1.0))))"
                   "(((91 . 2.0) (92 . 1.0) (93 . 1.0) (72 . 2.0) (10 5.0 3.0 0.0) (40 . 2.0) (50 . 0.0) (51 . 6.283) (73 . 1.0) (97 . 0.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 0.0 0.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 0.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)))"
                   "(((91 . 2.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (92 . 18.0) (72 . 1.0) (73 . 1.0) (93 . 2.0) (10 7.0 3.0 0.0) (42 . 1.0) (10 3.0 3.0 0.0) (42 . 1.0) (97 . 0.0) (98 . 0.0)) ((91 . 1.0) (92 . 3.0) (72 . 1.0) (73 . 1.0) (93 . 2.0) (10 7.0 3.0 0.0) (42 . 1.0) (10 3.0 3.0 0.0) (42 . 1.0) (97 . 0.0) (98 . 0.0)))")
                  ;; arcs; edges that end in it, or do not meet it; two that cross
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (list (tm (list (li 5.0 -9.0 5.0 9.0)) (ha (list (hp 1 0.5 sq))) '(2.0 3.0)) (tm (list (entmakex '((0 . \"ARC\") (10 5.0 0.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.14159265)))) (ha (list (hp 1 nil sq))) '(5.0 1.0))))"
                   "(((91 . 1.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 5.0 6.0 0.0) (11 5.0 -2.5 0.0) (72 . 2.0) (10 5.0 3.75 0.0) (40 . 6.25) (50 . 4.712) (51 . 5.64) (73 . 1.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 5.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 1.0) (92 . 1.0) (93 . 6.0) (72 . 2.0) (10 5.0 0.0 0.0) (40 . 3.0) (50 . 0.0) (51 . 3.142) (73 . 1.0) (72 . 1.0) (10 2.0 0.0 0.0) (11 0.0 0.0 0.0) (72 . 1.0) (10 0.0 0.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 8.0 0.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)))"
                   "(((91 . 1.0) (92 . 3.0) (72 . 1.0) (73 . 1.0) (93 . 4.0) (10 10.0 0.0 0.0) (42 . 0.0) (10 10.0 6.0 0.0) (42 . 0.0) (10 5.0 6.0 0.0) (42 . 0.0) (10 5.0 -2.5 0.0) (42 . 0.236) (97 . 0.0) (98 . 0.0)) ((91 . 1.0) (92 . 3.0) (72 . 1.0) (73 . 1.0) (93 . 6.0) (10 0.0 0.0 0.0) (42 . 0.0) (10 2.0 0.0 0.0) (42 . -1.0) (10 8.0 0.0 0.0) (42 . 0.0) (10 10.0 0.0 0.0) (42 . 0.0) (10 10.0 6.0 0.0) (42 . 0.0) (10 0.0 6.0 0.0) (42 . 0.0) (97 . 0.0) (98 . 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (list (tm (list (li 5.0 -3.0 5.0 4.0)) (ha (list (hp 1 nil sq))) '(2.0 3.0)) (tm (list (li 25.0 -3.0 25.0 4.0)) (ha (list (hp 1 nil sq))) '(2.0 3.0))))"
                   "(((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)))"
                   "(((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (progn (setq h (ha (list (hp 1 nil sq))) ed (list (li 5.0 -3.0 5.0 9.0) (li -3.0 3.0 13.0 3.0))) (list (tm ed h '(2.0 1.0)) (tm ed h '(8.0 5.0)))))"
                   "(((91 . 1.0) (92 . 1.0) (93 . 6.0) (72 . 1.0) (10 0.0 3.0 0.0) (11 5.0 3.0 0.0) (72 . 1.0) (10 5.0 3.0 0.0) (11 5.0 0.0 0.0) (72 . 1.0) (10 5.0 0.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 3.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)) ((91 . 2.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 5.0 3.0 0.0) (11 5.0 6.0 0.0) (72 . 1.0) (10 5.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 3.0 0.0) (72 . 1.0) (10 0.0 3.0 0.0) (11 5.0 3.0 0.0) (97 . 0.0) (92 . 1.0) (93 . 4.0) (72 . 1.0) (10 10.0 3.0 0.0) (11 5.0 3.0 0.0) (72 . 1.0) (10 5.0 3.0 0.0) (11 5.0 0.0 0.0) (72 . 1.0) (10 5.0 0.0 0.0) (11 10.0 0.0 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 3.0 0.0) (97 . 0.0) (98 . 1.0) (10 0.0 0.0 0.0)))"
                   "(((91 . 1.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 6.0) (10 10.0 0.0 0.0) (10 10.0 6.0 0.0) (10 0.0 6.0 0.0) (10 0.0 3.0 0.0) (10 5.0 3.0 0.0) (10 5.0 0.0 0.0) (97 . 0.0) (98 . 0.0)) ((91 . 2.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 10.0 0.0 0.0) (10 10.0 3.0 0.0) (10 5.0 3.0 0.0) (10 5.0 0.0 0.0) (97 . 0.0) (92 . 3.0) (72 . 0.0) (73 . 1.0) (93 . 4.0) (10 0.0 6.0 0.0) (10 0.0 3.0 0.0) (10 5.0 3.0 0.0) (10 5.0 6.0 0.0) (97 . 0.0) (98 . 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test hatch-of-a-boundary-with-arcs
  ;; probes/sunset/probe-hatches-frames-overrides.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; one that turns clockwise
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (defun ha (loops / a) (entmakex (append (list '(0 . \"HATCH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbHatch\") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) '(2 . \"SOLID\") '(70 . 1) '(71 . 0) (cons 91 (length loops))) (apply 'append loops) '((75 . 1) (76 . 1) (98 . 1) (10 0.0 0.0))))) (defun hp (flag bu ps) (append (list (cons 92 (+ 2 flag)) (cons 72 (if bu 1 0)) '(73 . 1) (cons 93 (length ps))) (apply 'append (mapcar '(lambda (p) (if bu (list (cons 10 p) (cons 42 (if (equal p (car ps)) bu 0.0))) (list (cons 10 p)))) ps)) '((97 . 0)))) (setq sq '((0.0 0.0) (10.0 0.0) (10.0 6.0) (0.0 6.0))) (defun lp (e) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) '(91 92 93 72 10 11 40 42 50 51 73 97 98))) (cdr (member (assoc 2 (entget e)) (entget e)))))) (defun tm (edges e p) (command \"_.TRIM\") (foreach x edges (command x)) (command \"\" (list e p) \"\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (lp e)) (setvar \"TRIMEXTENDMODE\" 0) (command \"_.-HATCH\" \"_P\" \"_S\" \"\") (mapcar '(lambda (b) (command \"_.-HATCH\" \"_S\" (entmakex (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 4) '(70 . 1) '(10 0.0 0.0) (cons 42 b) '(10 10.0 0.0) '(10 10.0 6.0) '(10 0.0 6.0))) \"\" \"\") (cons (cdr (assoc 2 (entget (entlast)))) (lp (entlast)))) '(0.5 -0.3)))"
                   "((\"_SOLID\" (91 . 1.0) (92 . 1.0) (93 . 4.0) (72 . 2.0) (10 5.0 3.75 0.0) (40 . 6.25) (50 . 3.785) (51 . 5.64) (73 . 1.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 0.0 0.0) (97 . 1.0) (98 . 1.0) (10 0.0 0.0 0.0)) (\"_SOLID\" (91 . 1.0) (92 . 1.0) (93 . 4.0) (72 . 2.0) (10 5.0 -7.583 0.0) (40 . 9.083) (50 . 4.129) (51 . 5.295) (73 . 0.0) (72 . 1.0) (10 10.0 0.0 0.0) (11 10.0 6.0 0.0) (72 . 1.0) (10 10.0 6.0 0.0) (11 0.0 6.0 0.0) (72 . 1.0) (10 0.0 6.0 0.0) (11 0.0 0.0 0.0) (97 . 1.0) (98 . 1.0) (10 0.0 0.0 0.0)))"
                   "((\"SOLID\" (91 . 1.0) (92 . 3.0) (72 . 1.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (42 . 0.5) (10 10.0 0.0 0.0) (42 . 0.0) (10 10.0 6.0 0.0) (42 . 0.0) (10 0.0 6.0 0.0) (42 . 0.0) (97 . 1.0) (98 . 0.0)) (\"SOLID\" (91 . 1.0) (92 . 3.0) (72 . 1.0) (73 . 1.0) (93 . 4.0) (10 0.0 0.0 0.0) (42 . -0.3) (10 10.0 0.0 0.0) (42 . 0.0) (10 10.0 6.0 0.0) (42 . 0.0) (10 0.0 6.0 0.0) (42 . 0.0) (97 . 1.0) (98 . 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test texts-as-edges
  ;; probes/sunset/probe-hatches-frames-overrides.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the frame of a TEXT, an MTEXT, an ATTDEF
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (setvar \"TRIMEXTENDMODE\" 0) (defun fr (x a p / e) (setq x (entmakex x) e (apply 'li a)) (command \"_.TRIM\" x \"\" (list e p) \"\") (entdel x) (setq x (list (cdr (assoc 10 (entget e))) (cdr (assoc 11 (entget e))))) (entdel e) (rd x)) (defun tx (l) (append l '((40 . 3.0) (1 . \"HHH\")))) (setq lv '(-30.0 0.1 60.0 0.1) lm '(-30.0 -0.1 60.0 -0.1) up '(0.1 -30.0 0.1 60.0)) (list (fr (tx '((0 . \"TEXT\") (10 0.0 0.0 0.0))) lv '(-20.0 0.1)) (fr (tx '((0 . \"TEXT\") (10 0.0 0.0 0.0))) lv '(55.0 0.1)) (fr (tx '((0 . \"TEXT\") (10 0.0 0.0 0.0))) up '(0.1 50.0)) (fr (tx '((0 . \"TEXT\") (10 0.0 0.0 0.0) (50 . 0.5))) '(-30.0 1.0 60.0 1.0) '(55.0 1.0)) (fr (tx '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 0.0 0.0) (41 . 20.0) (71 . 1))) lm '(-20.0 -0.1)) (fr (tx '((0 . \"MTEXT\") (100 . \"AcDbEntity\") (100 . \"AcDbMText\") (10 0.0 0.0 0.0) (41 . 20.0) (71 . 1))) lm '(55.0 -0.1)) (fr (append (tx '((0 . \"ATTDEF\") (10 0.0 0.0 0.0))) '((2 . \"HHH\") (3 . \"P\") (70 . 0))) lv '(55.0 0.1))))"
                   "(((-0.414 0.1 0.0) (60.0 0.1 0.0)) ((-30.0 0.1 0.0) (9.492 0.1 0.0)) ((0.1 -30.0 0.0) (0.1 3.75 0.0)) ((-30.0 1.0 0.0) (3.395 1.0 0.0)) ((-1.0 -0.1 0.0) (60.0 -0.1 0.0)) ((-30.0 -0.1 0.0) (21.0 -0.1 0.0)) ((-30.0 0.1 0.0) (60.0 0.1 0.0)))"
                   "(((-0.414 0.1 0.0) (60.0 0.1 0.0)) ((-30.0 0.1 0.0) (9.492 0.1 0.0)) ((0.1 -30.0 0.0) (0.1 3.75 0.0)) ((-30.0 1.0 0.0) (3.395 1.0 0.0)) ((-0.75 -0.1 0.0) (60.0 -0.1 0.0)) ((-30.0 -0.1 0.0) (9.157 -0.1 0.0)) ((-30.0 0.1 0.0) (9.492 0.1 0.0)))")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test layer-properties-of-a-viewport
  ;; probes/sunset/probe-hatches-frames-overrides.lsp and -2.lsp: AutoCAD 2022, BricsCAD V25 and V27
  (dolist (case '(
                  ;; the records of a layer; the value the layer has
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (command \"_.-LAYER\" \"_N\" \"L1,L2\" \"\") (setvar \"CTAB\" (car (layoutlist))) (command \"_.MVIEW\" '(1.0 1.0) '(5.0 4.0)) (setq v1 (entlast)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v2)))) (defun ov (n / x r) (setq x (cdr (assoc 360 (entget (tblobjname \"LAYER\" n))))) (if x (foreach p (entget x) (if (= 3 (car p)) (setq r (cons (cons (cdr p) (mapcar '(lambda (g) (if (member (car g) '(335 343)) (cdr (assoc (if (= 335 (car g)) 69 2) (entget (cdr g)))) (cdr g))) (cdr (member (assoc 280 (dictsearch x (cdr p))) (dictsearch x (cdr p)))))) r))))) (reverse r)) (command \"_.VPLAYER\" \"_C\" \"3\" \"L1\" \"_C\" \"_LW\" \"0.5\" \"L1\" \"_C\" \"_TR\" \"40\" \"L1\" \"_C\" \"_LT\" \"Continuous\" \"L1\" \"_C\" \"\") (setq r1 (ov \"L1\")) (setvar \"CVPORT\" (cdr (assoc 69 (entget v1)))) (command \"_.VPLAYER\" \"_C\" \"_T\" \"10,20,30\" \"L1\" \"_C\" \"\") (setq r2 (ov \"L1\")) (command \"_.VPLAYER\" \"_C\" \"7\" \"L1\" \"_A\" \"\") (list r1 r2 (ov \"L1\")))"
                   "(((\"ADSK_XREC_LAYER_ALPHA_OVR\" \"{ADSK_LYR_ALPHA_OVERRIDE\" 4 33554585 \"}\") (\"ADSK_XREC_LAYER_COLOR_OVR\" \"{ADSK_LYR_COLOR_OVERRIDE\" 4 -1023410173 \"}\") (\"ADSK_XREC_LAYER_LINETYPE_OVR\" \"{ADSK_LYR_LINETYPE_OVERRIDE\" 4 \"Continuous\" \"}\") (\"ADSK_XREC_LAYER_LINEWT_OVR\" \"{ADSK_LYR_LINEWT_OVERRIDE\" 4 50 \"}\")) ((\"ADSK_XREC_LAYER_ALPHA_OVR\" \"{ADSK_LYR_ALPHA_OVERRIDE\" 4 33554585 \"}\") (\"ADSK_XREC_LAYER_COLOR_OVR\" \"{ADSK_LYR_COLOR_OVERRIDE\" 3 -1039526882 \"}\" \"{ADSK_LYR_COLOR_OVERRIDE\" 4 -1023410173 \"}\") (\"ADSK_XREC_LAYER_LINETYPE_OVR\" \"{ADSK_LYR_LINETYPE_OVERRIDE\" 4 \"Continuous\" \"}\") (\"ADSK_XREC_LAYER_LINEWT_OVR\" \"{ADSK_LYR_LINEWT_OVERRIDE\" 4 50 \"}\")) ((\"ADSK_XREC_LAYER_ALPHA_OVR\" \"{ADSK_LYR_ALPHA_OVERRIDE\" 4 33554585 \"}\") (\"ADSK_XREC_LAYER_COLOR_OVR\" \"{ADSK_LYR_COLOR_OVERRIDE\" 1 -1023410169 \"}\" \"{ADSK_LYR_COLOR_OVERRIDE\" 2 -1023410169 \"}\" \"{ADSK_LYR_COLOR_OVERRIDE\" 3 -1023410169 \"}\" \"{ADSK_LYR_COLOR_OVERRIDE\" 4 -1023410169 \"}\") (\"ADSK_XREC_LAYER_LINETYPE_OVR\" \"{ADSK_LYR_LINETYPE_OVERRIDE\" 4 \"Continuous\" \"}\") (\"ADSK_XREC_LAYER_LINEWT_OVR\" \"{ADSK_LYR_LINEWT_OVERRIDE\" 4 50 \"}\")))"
                   "(((\"ADSK_XREC_LAYER_ALPHA_OVR\" \"{ADSK_LYR_ALPHA_OVERRIDE\" 4 33554585 \"}\") (\"ADSK_XREC_LAYER_COLOR_OVR\" \"{ADSK_LYR_COLOR_OVERRIDE\" 4 -1023410173 \"}\") (\"ADSK_XREC_LAYER_LINEWT_OVR\" \"{ADSK_LYR_LINEWT_OVERRIDE\" 4 50 \"}\")) ((\"ADSK_XREC_LAYER_ALPHA_OVR\" \"{ADSK_LYR_ALPHA_OVERRIDE\" 4 33554585 \"}\") (\"ADSK_XREC_LAYER_COLOR_OVR\" \"{ADSK_LYR_COLOR_OVERRIDE\" 4 -1023410173 \"}\" \"{ADSK_LYR_COLOR_OVERRIDE\" 3 -1039526882 \"}\") (\"ADSK_XREC_LAYER_LINEWT_OVR\" \"{ADSK_LYR_LINEWT_OVERRIDE\" 4 50 \"}\")) ((\"ADSK_XREC_LAYER_ALPHA_OVR\" \"{ADSK_LYR_ALPHA_OVERRIDE\" 4 33554585 \"}\") (\"ADSK_XREC_LAYER_LINEWT_OVR\" \"{ADSK_LYR_LINEWT_OVERRIDE\" 4 50 \"}\")))")
                  ("(vl-load-com) (defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (if (listp (cdr x)) (mapcar 'rd x) (cons (car x) (rd (cdr x))))) (T x))) (defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0)))) (defun gs (e l) (mapcar '(lambda (p) (cons (car p) (rd (cdr p)))) (vl-remove-if-not '(lambda (p) (member (car p) l)) (entget e)))) (entmake '((0 . \"POINT\") (10 -50.0 -50.0 0.0))) (setq mk0 (entlast)) (defun ne (l / e r) (setq e (entnext mk0)) (while e (if (/= \"SEQEND\" (cdr (assoc 0 (entget e)))) (setq r (cons (cons (cdr (assoc 0 (entget e))) (gs e l)) r))) (setq e (entnext e))) (reverse r)) (defun at (e x y) (list e (list x y 0.0))) (setvar \"TRIMEXTENDMODE\" 0) (setvar \"EDGEMODE\" 0) (setvar \"PROJMODE\" 1) (setvar \"CMDECHO\" 0) (progn (command \"_.-LAYER\" \"_N\" \"L1,L2\" \"\") (setvar \"CTAB\" (car (layoutlist))) (command \"_.MVIEW\" '(1.0 1.0) '(5.0 4.0)) (setq v1 (entlast)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v2)))) (defun ov (n / x r) (setq x (cdr (assoc 360 (entget (tblobjname \"LAYER\" n))))) (if x (foreach p (entget x) (if (= 3 (car p)) (setq r (cons (cons (cdr p) (mapcar '(lambda (g) (if (member (car g) '(335 343)) (cdr (assoc (if (= 335 (car g)) 69 2) (entget (cdr g)))) (cdr g))) (cdr (member (assoc 280 (dictsearch x (cdr p))) (dictsearch x (cdr p)))))) r))))) (reverse r)) (command \"_.VPLAYER\" \"_C\" \"5\" \"L2\" \"_A\" \"\") (list (length (cdar (ov \"L2\"))) (cdr (assoc 62 (tblsearch \"LAYER\" \"L2\")))))"
                   "(16 7)"
                   "(16 7)")))
    (destructuring-bind (source autocad bricscad) case
      (loop for (dialect expected) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,bricscad))
            for got = (%activex-print dialect (concatenate 'string +property-objects+ source))
            do (is (string-equal expected got) "~A: ~A~% gives ~A" dialect source got)))))

(test vplayeroverrides
  ;; AutoCAD only (BricsCAD has no such variable): 1 when the current
  ;; viewport of a layout has a property of its own for a layer.
  (is (string= "(1 0)"
               (%activex-print :autocad-2022 "(progn (command \"_.-LAYER\" \"_N\" \"L1\" \"\") (setvar \"CTAB\" (car (layoutlist))) (command \"_.MVIEW\" '(1.0 1.0) '(5.0 4.0)) (setq v1 (entlast)) (command \"_.MVIEW\" '(6.0 1.0) '(9.0 4.0)) (setq v2 (entlast)) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v2)))) (command \"_.VPLAYER\" \"_C\" \"3\" \"L1\" \"_C\" \"\") (setq o1 (getvar \"VPLAYEROVERRIDES\")) (setvar \"CVPORT\" (cdr (assoc 69 (entget v1)))) (list o1 (getvar \"VPLAYEROVERRIDES\")))"))))
