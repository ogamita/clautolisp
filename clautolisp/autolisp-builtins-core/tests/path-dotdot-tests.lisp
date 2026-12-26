(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The `..'-path portability warning (cad-path-dotdot-resolution).
;;;;
;;;; `..' resolution is not portable: POSIX hosts (clautolisp everywhere,
;;;; BricsCAD on macOS) walk the tree physically (UP), Windows CADs
;;;; collapse `..' textually (BACK), and the two disagree once a symbolic
;;;; link precedes the `..'. So open / findfile / load warn on any path
;;;; with a `..' component in every dialect EXCEPT --lax. Probed matrix
;;;; and decision: see the issue.

;;; --- the pure component predicate -------------------------------------

(test path-dotdot-predicate-detects-real-components
  (flet ((hit (p) (clautolisp.autolisp-runtime:autolisp-path-has-dotdot-component-p p)))
    ;; positives — `..' is a whole path component (either separator)
    (is (hit ".."))
    (is (hit "../x"))
    (is (hit "a/../b"))
    (is (hit "a/b/.."))
    (is (hit "/abs/../x"))
    (is (hit "a\\..\\b"))
    (is (hit "C:\\t\\..\\u"))
    ;; negatives — `..' only as a substring, or no `..' at all
    (is (not (hit "a..b")))
    (is (not (hit "..foo")))
    (is (not (hit "foo..")))
    (is (not (hit "a/b/c.txt")))
    (is (not (hit "")))
    (is (not (hit "dotdot/notup.txt")))))

;;; --- the dialect-gated warning ----------------------------------------

(defun %set-test-dialect (name)
  "Point the current session's dialect at the descriptor named NAME."
  (clautolisp.autolisp-runtime:set-runtime-session-dialect
   (clautolisp.autolisp-runtime:evaluation-context-session
    (clautolisp.autolisp-runtime:current-evaluation-context))
   (clautolisp.autolisp-reader:find-autolisp-dialect name)))

(defun %warning-for (dialect path who)
  "Run WHO's emitter for PATH under DIALECT and return what reached
*ERROR-OUTPUT* (fresh session per call, so dedup never masks the result)."
  (setup-mock-evaluation-context)
  (%set-test-dialect dialect)
  (let ((*error-output* (make-string-output-stream)))
    (clautolisp.autolisp-runtime:emit-dotdot-path-portability-warning path who)
    (get-output-stream-string *error-output*)))

(test path-dotdot-warns-in-vendor-and-clautolisp-errors-in-strict
  ;; A ..-path is a common-operator divergence: every dialect but --lax flags it.
  ;; Under the :warn dialects it warns-and-proceeds; under --strict, whose default
  ;; portability-warning mode is :error since the section-7 rework (clautolisp
  ;; 2.5.324), it SIGNALS :non-portable-construct and the operation does not run.
  (dolist (dialect '("autocad-2026" "bricscad-v26" "clautolisp"))
    (is (search "path-dotdot" (%warning-for dialect "a/sub/../t.txt" "FINDFILE"))
        "dialect ~A should warn on a ..-path" dialect))
  (setup-mock-evaluation-context)
  (%set-test-dialect "strict")
  (let ((*error-output* (make-string-output-stream)))
    (is (eq :non-portable-construct
            (handler-case
                (progn
                  (clautolisp.autolisp-runtime:emit-dotdot-path-portability-warning
                   "a/sub/../t.txt" "FINDFILE")
                  :no-error)
              (clautolisp.autolisp-runtime:autolisp-runtime-error (c)
                (clautolisp.autolisp-runtime:autolisp-runtime-error-code c))))
        "--strict must REFUSE a ..-path, not merely warn")))

(test path-dotdot-silent-in-lax
  (is (zerop (length (%warning-for "lax" "a/sub/../t.txt" "OPEN")))))

(test path-dotdot-silent-on-clean-path
  (is (zerop (length (%warning-for "strict" "a/sub/t.txt" "OPEN")))))

(test path-dotdot-deduped-per-path-per-session
  (setup-mock-evaluation-context)
  ;; Dedup is dialect-independent; exercise it under a :warn dialect, since
  ;; --strict now SIGNALS on the first ..-path (section-7 rework) and the dedup
  ;; could not be observed. The strict error is asserted by the sibling above.
  (%set-test-dialect "autocad-2026")
  (let ((*error-output* (make-string-output-stream)))
    ;; same path twice -> one warning; a different ..-path -> another
    (clautolisp.autolisp-runtime:emit-dotdot-path-portability-warning "a/../t.txt" "OPEN")
    (clautolisp.autolisp-runtime:emit-dotdot-path-portability-warning "a/../t.txt" "OPEN")
    (clautolisp.autolisp-runtime:emit-dotdot-path-portability-warning "b/../u.txt" "OPEN")
    (let ((n (with-input-from-string
                 (s (get-output-stream-string *error-output*))
               (loop for line = (read-line s nil) while line
                     count (search "path-dotdot" line)))))
      (is (eql 2 n)))))

(test path-dotdot-fires-through-builtin-findfile
  (setup-mock-evaluation-context)
  ;; Under a :warn dialect the warning fires through FINDFILE and proceeds;
  ;; --strict would signal (section-7 rework), covered by the strict assertion in
  ;; path-dotdot-warns-in-vendor-and-clautolisp-errors-in-strict.
  (%set-test-dialect "autocad-2026")
  (let ((*error-output* (make-string-output-stream)))
    ;; the target need not exist — the warning is about the path shape
    (clautolisp.autolisp-builtins-core::builtin-findfile
     (clautolisp.autolisp-runtime:make-autolisp-string "no/such/../file.txt"))
    (is (search "path-dotdot" (get-output-stream-string *error-output*)))))

;;;; The `/...' subfolder-recursion warning, platform-gated to Windows
;;;; (dialect-platform-version-axis.issue). AutoCAD-Windows accepts the
;;;; `...' support/trusted-path wildcard only with a BACK slash (`\...');
;;;; the forward-slash `/...' spelling works under clautolisp and
;;;; AutoCAD-mac but not AutoCAD-Windows — so it warns only when the
;;;; active dialect targets a windows platform.

;;; --- the pure component predicate -------------------------------------

(test slash-ellipsis-predicate-detects-forward-slash-wildcard
  (flet ((hit (p) (clautolisp.autolisp-runtime:autolisp-path-has-forward-slash-ellipsis-p p)))
    ;; positives — `...' component introduced by a forward slash
    (is (hit "/..."))
    (is (hit "support/..."))
    (is (hit "a/.../b"))
    (is (hit "C:/Data/..."))
    ;; negatives — back-slash spelling (the AutoCAD-Windows one), no
    ;; wildcard, or `...' not a whole component
    (is (not (hit "support\\...")))
    (is (not (hit "a\\...\\b")))
    (is (not (hit "a/b/c.txt")))
    (is (not (hit "a/....")))       ; four dots, not the `...' wildcard
    (is (not (hit "")))
    (is (not (hit "...")))))        ; no leading forward slash

;;; --- the platform-gated warning ---------------------------------------

(defun %slash-ellipsis-warning-for (dialect path who)
  "Run the `/...' emitter for PATH under DIALECT and return what reached
*ERROR-OUTPUT* (fresh session per call, so dedup never masks the result)."
  (setup-mock-evaluation-context)
  (%set-test-dialect dialect)
  (let ((*error-output* (make-string-output-stream)))
    (clautolisp.autolisp-runtime:emit-forward-slash-ellipsis-portability-warning path who)
    (get-output-stream-string *error-output*)))

(test slash-ellipsis-warns-on-autocad-windows
  (is (search "path-slash-ellipsis"
              (%slash-ellipsis-warning-for "autocad" "support/..." "FINDFILE"))
      "the windows AutoCAD dialect should flag a forward-slash `/...'")
  ;; explicit windows version too
  (is (search "path-slash-ellipsis"
              (%slash-ellipsis-warning-for "autocad-2026" "support/..." "FINDFILE"))))

(test slash-ellipsis-silent-on-autocad-mac
  (is (zerop (length (%slash-ellipsis-warning-for "autocad-mac" "support/..." "FINDFILE")))))

(test slash-ellipsis-silent-in-neutral-profiles
  ;; strict / clautolisp / lax carry no platform -> silent
  (dolist (dialect '("strict" "clautolisp" "lax"))
    (is (zerop (length (%slash-ellipsis-warning-for dialect "support/..." "OPEN")))
        "neutral dialect ~A must not flag `/...'" dialect)))

(test slash-ellipsis-silent-on-clean-and-backslash-path
  (is (zerop (length (%slash-ellipsis-warning-for "autocad" "support/sub" "FINDFILE"))))
  ;; back-slash spelling is the correct AutoCAD-Windows one -> no warning
  (is (zerop (length (%slash-ellipsis-warning-for "autocad" "support\\..." "FINDFILE")))))

(test slash-ellipsis-fires-through-builtin-findfile
  (setup-mock-evaluation-context)
  (%set-test-dialect "autocad")
  (let ((*error-output* (make-string-output-stream)))
    (clautolisp.autolisp-builtins-core::builtin-findfile
     (clautolisp.autolisp-runtime:make-autolisp-string "no/such/.../file.txt"))
    (is (search "path-slash-ellipsis" (get-output-stream-string *error-output*)))))
