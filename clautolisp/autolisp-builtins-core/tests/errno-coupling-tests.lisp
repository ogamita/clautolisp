(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; ERRNO coupling tests (Phase-3 follow-up).
;;;;
;;;; Each test asserts the documented (failure-code, success-reset)
;;;; pair for an in-scope builtin per the AutoLISP "Error Codes
;;;; Reference" -- the 86-row table at
;;;;   help.autodesk.com/cloudhelp/2015/ENU/AutoCAD-AutoLISP/files/
;;;;   GUID-97327347-2A13-4CBC-BDBF-979C7F1CABD5.htm
;;;;
;;;; Tests do NOT assert that ERRNO is reset to 0 on every call:
;;;; per AutoCAD's own note, ERRNO "is not always cleared to zero",
;;;; so the contract is "reset on success of an ERRNO-coupling
;;;; builtin" -- which is what the wiring in api.lisp does.

(defun setup-mock-evaluation-context ()
  "Install a fresh evaluation context backed by a default cador.
Returns the context."
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (let* ((session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:current-evaluation-context)))
         (mock    (clautolisp.cador:make-cador)))
    (setf (clautolisp.autolisp-runtime.internal::runtime-session-host session)
          mock)
    (clautolisp.autolisp-runtime:current-evaluation-context)))

;;; --- File / IO --------------------------------------------------

(test errno-findfile-on-miss-sets-22
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-findfile
                 (make-autolisp-string "/no/such/path/anywhere"))))
    (is (null result))
    (is (eql 22 (autolisp-errno)))))

(test findfile-unmappable-path-returns-nil-not-cl-error
  ;; Regression (MSYS2 runner, 2026-08-07): on a cross-frame host the
  ;; pathname-mapping layer raises UNMAPPABLE-PATH for an absolute path with
  ;; no mount entry. That CL condition must NOT escape the AutoLISP builtin:
  ;; findfile of a missing/unmappable path returns nil (errno 22), never a
  ;; raw UNMAPPABLE-PATH. Force a cross-frame (WSL run / native build) pair
  ;; so map-in genuinely hits the unmappable branch on this Linux host.
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let ((clautolisp.pathname-mapping:*run-environment*
          (clautolisp.pathname-mapping:make-environment-for-kind
           :wsl :home "/home/pjb"))
        (clautolisp.pathname-mapping:*build-environment*
          (clautolisp.pathname-mapping:make-environment-for-kind
           :native-windows :home "C:/Users/pjb")))
    (let ((result (handler-case
                      (clautolisp.autolisp-builtins-core::builtin-findfile
                       (make-autolisp-string "/no/such/rootfs/path/xyz"))
                    (clautolisp.pathname-mapping:unmappable-path () :leaked))))
      (is (null result)
          "findfile of an unmappable path must return nil, got ~S" result)
      (is (eql 22 (autolisp-errno))))))

(test errno-findfile-on-hit-resets-to-0
  (setup-mock-evaluation-context)
  (set-autolisp-errno 99)
  (let* ((tempdir (uiop:temporary-directory))
         (tempfile (merge-pathnames
                    (format nil "errno-coupling-~A.txt" (random 1000000))
                    tempdir)))
    (with-open-file (s tempfile :direction :output :if-does-not-exist :create
                       :if-exists :supersede)
      (write-string "ok" s))
    (let ((result (clautolisp.autolisp-builtins-core::builtin-findfile
                   (make-autolisp-string (namestring tempfile)))))
      (is (typep result 'autolisp-string))
      (is (eql 0 (autolisp-errno))))
    (when (probe-file tempfile) (delete-file tempfile))))

(test errno-findtrustedfile-on-miss-sets-22
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-findtrustedfile
                 (make-autolisp-string "/no/such/trusted/path"))))
    (is (null result))
    (is (eql 22 (autolisp-errno)))))

(test errno-open-on-miss-sets-22
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-open
                 (make-autolisp-string "/no/such/file")
                 (make-autolisp-string "r"))))
    (is (null result))
    (is (eql 22 (autolisp-errno)))))

;; LOAD of a missing file leaves ERRNO 0 on AutoCAD 2022 and BricsCAD,
;; with or without ONFAILURE (sunset campaign B6, probe-load-encoding.lsp,
;; 2026-11-17). It used to set 73 here (and 5 on the signalling path).

(test errno-load-missing-with-onfailure-leaves-0
  (setup-mock-evaluation-context)
  (set-autolisp-errno 99)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-load (make-autolisp-string "/no/such/script")
                              :marker-symbol)))
    (is (eq :marker-symbol result))
    (is (eql 0 (autolisp-errno)))))

(test errno-read-line-on-eof-sets-8
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let* ((tempfile (merge-pathnames
                    (format nil "errno-readline-~A.txt" (random 1000000))
                    (uiop:temporary-directory))))
    (unwind-protect
         (progn
           (with-open-file (s tempfile :direction :output
                              :if-does-not-exist :create
                              :if-exists :supersede)
             (write-line "one" s))
           (let ((file (clautolisp.autolisp-builtins-core::builtin-open (make-autolisp-string (namestring tempfile))
                                     (make-autolisp-string "r"))))
             (let ((first (clautolisp.autolisp-builtins-core::builtin-read-line file)))
               (is (typep first 'autolisp-string))
               (is (eql 0 (autolisp-errno))))
             (let ((eof (clautolisp.autolisp-builtins-core::builtin-read-line file)))
               (is (null eof))
               (is (eql 8 (autolisp-errno))))
             (clautolisp.autolisp-builtins-core::builtin-close file)))
      (when (probe-file tempfile) (delete-file tempfile)))))

;;; --- Entity access ---------------------------------------------

(test errno-handent-bad-handle-sets-13
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  ;; A handle like "ZZZ" never resolves on a fresh cador.
  (let ((result (clautolisp.autolisp-builtins-core::builtin-handent (make-autolisp-string "ZZZ"))))
    (is (null result))
    (is (eql 13 (autolisp-errno)))))

(test errno-entget-on-bad-ename-sets-2
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let* ((host (clautolisp.autolisp-runtime:current-evaluation-host))
         ;; A fabricated ename that doesn't correspond to any entity.
         (ename (clautolisp.autolisp-runtime:make-autolisp-ename
                 :value "NOTAREALENAME")))
    (declare (ignore host))
    (let ((result (clautolisp.autolisp-builtins-core::builtin-entget ename)))
      (is (null result))
      (is (eql 2 (autolisp-errno))))))

;;; --- Selection sets --------------------------------------------

(test errno-ssname-out-of-range-is-left-alone
  ;; both products: probes/sunset/probe-selection-functions.lsp
  ;; Construct a real (singleton) pickset via the public SSADD path
  ;; so SSNAME's out-of-range path returns nil cleanly without
  ;; triggering the "released pickset" error.
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let* ((host (clautolisp.autolisp-runtime:current-evaluation-host))
         ;; The mock host populates a few default entities; entlast
         ;; gives us a real ename we can SSADD into a pickset.
         (data (list (cons 0 "LINE") (cons 8 "0")
                     (cons 10 (list 0.0d0 0.0d0 0.0d0))
                     (cons 11 (list 1.0d0 1.0d0 0.0d0))))
         (ename-list (clautolisp.autolisp-host:host-entmake host data))
         (ename (cdr (assoc -1 ename-list)))
         (pickset (clautolisp.autolisp-host:host-ssadd host nil ename)))
    (declare (ignorable ename-list))
    ;; Index 99 is well beyond a singleton's [0..0] range.
    (let ((result (clautolisp.autolisp-builtins-core::builtin-ssname pickset 99)))
      (is (null result))
      (is (eql 0 (autolisp-errno))))))

;;; --- Symbol tables ---------------------------------------------

(test errno-tblsearch-miss-leaves-errno-alone
  ;; A missing NAME in a valid table KIND is documented to return
  ;; nil but is NOT an error -- ERRNO is left alone.
  (setup-mock-evaluation-context)
  (set-autolisp-errno 99)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-tblsearch
                 (make-autolisp-string "LAYER")
                 (make-autolisp-string "Nonexistent"))))
    (is (null result))
    ;; 99 was the pre-call value; the spec note about "ERRNO is not
    ;; always cleared to zero" applies: we do NOT clobber it on a
    ;; legitimate not-found return.
    (is (eql 99 (autolisp-errno)))))

(test errno-tblsearch-hit-resets-to-0
  (setup-mock-evaluation-context)
  (set-autolisp-errno 99)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-tblsearch
                 (make-autolisp-string "LAYER")
                 (make-autolisp-string "0"))))
    (is (not (null result)))
    (is (eql 0 (autolisp-errno)))))

;;; --- Tablet stub ------------------------------------------------

(test errno-tablet-stub-sets-68
  (setup-mock-evaluation-context)
  (set-autolisp-errno 0)
  (let ((result (clautolisp.autolisp-builtins-core::builtin-tablet 0)))
    (is (null result))
    (is (eql 68 (autolisp-errno)))))

;;; --- OPEN read path maps in (windows-msys-paths-in-autolisp-load) ------

(test open-read-resolver-maps-in-the-user-frame-path
  ;; Regression: OPEN's resolver (RESOLVE-OPEN-SEARCH-PATHNAME) must MAP-IN
  ;; the user/run-frame path, the way LOAD and the vl-file-* builtins do
  ;; via RESOLVE-OPEN-PATHNAME. On the MSYS2 runner the program hands OPEN a
  ;; /c/... path; here a synthetic run-frame mount stands in for /c/ and is
  ;; pointed at a real directory on THIS host, so the mapping is exercised
  ;; on Linux. Before the fix the resolver only normalised separators and
  ;; the mapped path was never reached.
  (let* ((dir (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "clal-openmap-~36R/" (random (expt 36 8)))
                                (uiop:temporary-directory))))
         (file (merge-pathnames "a.lsp" dir)))
    (ensure-directories-exist dir)
    (unwind-protect
         (progn
           (with-open-file (s file :direction :output :if-exists :supersede
                                   :if-does-not-exist :create)
             (write-string "(princ)" s))
           (let ((clautolisp.pathname-mapping:*run-environment*
                   (clautolisp.pathname-mapping:make-environment-for-kind
                    :wsl :home "/home/pjb"
                    :mount-table
                    (list (clautolisp.pathname-mapping:make-mount-entry
                           :frame-prefix "/synthetic/"
                           :canonical-prefix (namestring dir)))))
                 (clautolisp.pathname-mapping:*build-environment*
                   (clautolisp.pathname-mapping:identity-environment)))
             (let ((resolved (clautolisp.autolisp-builtins-core::resolve-open-search-pathname
                              "/synthetic/a.lsp" "OPEN" :must-exist)))
               (is (and resolved (probe-file resolved))
                   "OPEN resolver did not map /synthetic/a.lsp onto the real file; got ~S"
                   resolved)
               (is (equal (truename file) (truename resolved))))))
      (ignore-errors (delete-file file))
      (ignore-errors (uiop:delete-empty-directory dir)))))

;;; --- BricsCAD: caught errors and file misses leave ERRNO alone ------

(defun %errno-after-under-dialect (dialect form)
  "ERRNO read right after FORM (AutoLISP text), in the same top-level form,
under DIALECT, ERRNO set to 0 first."
  (reset-autolisp-symbol-table)
  (%al (format nil "(progn (setq *AUTOLISP-DIALECT* '~A) (setvar \"ERRNO\" 0) ~A (getvar \"ERRNO\"))"
               dialect form)))

(test bricscad-caught-errors-and-file-misses-leave-errno
  "BricsCAD V25.2 / V27.1 Windows left ERRNO 0 after every error
VL-CATCH-ALL-APPLY caught and after OPEN / FINDFILE of a missing file
(errno-eol-probe.lsp section G, 2026-12-14); the clautolisp dialect keeps
its codes."
  (let ((*error-output* (make-broadcast-stream)))
    (dolist (form '("(vl-catch-all-apply '+ (list 1 \"a\"))"
                    "(vl-catch-all-apply '/ (list 1 0))"
                    "(vl-catch-all-apply 'exit nil)"
                    "(vl-catch-all-apply 'error (list \"x\"))"
                    "(open \"/no/such/dir/errno-probe.txt\" \"r\")"
                    "(findfile \"/no/such/dir/errno-probe.lsp\")"))
      (is (eql 0 (%errno-after-under-dialect "bricscad-v27" form)) "bricscad ~A" form))
    (is (eql 4 (%errno-after-under-dialect "clautolisp" "(vl-catch-all-apply '+ (list 1 \"a\"))")))
    (is (eql 22 (%errno-after-under-dialect "clautolisp"
                                            "(open \"/no/such/dir/errno-probe.txt\" \"r\")")))))

(test vl-catch-all-apply-catches-an-undefined-function
  "(vl-catch-all-apply 'undefined-function nil) returns a catch-all error
object (BricsCAD V25.2 / V27.1, errno-eol-probe.lsp G6, 2026-12-14); the
function used to be resolved outside the catch, so the error escaped."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (make-broadcast-stream)))
    (is (%al "(vl-catch-all-error-p (vl-catch-all-apply 'errno-probe-no-such-function nil))"))))
