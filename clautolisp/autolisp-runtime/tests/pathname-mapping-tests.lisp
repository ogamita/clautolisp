(in-package #:clautolisp.autolisp-runtime.tests)

(in-suite autolisp-runtime-suite)

(test synchronize-process-environment-does-both-halves
  "One function, because the two halves must not be separable.

They were written out in the clautolisp tool's startup, alfe copied the
cwd half and missed the run-frame half, and `alfe --clautolisp' then
failed to load an MSYS2 /c/... path that `clautolisp' loaded
(windows-msys-paths-in-autolisp-load-alfe.issue). An embedder that
copies half of a startup is the failure this pins.

Everything the function sets is BOUND here, not left behind. It used to
be left behind, and on the MSYS2 Windows runner the run frame it
installed made every later suite see MSYS2 paths: FINDFILE answered
\"/c/tmp/...\" where the builtins-core tests expect \"C:/tmp/...\"
(sync-env-test-leaks-run-frame.issue). Linux never showed it, because
its run frame is the identity."
  (let ((clautolisp.pathname-mapping:*run-environment*
          clautolisp.pathname-mapping:*run-environment*)
        (*default-pathname-defaults* *default-pathname-defaults*)
        (clautolisp.autolisp-runtime.internal::*autolisp-current-directory*
          clautolisp.autolisp-runtime.internal::*autolisp-current-directory*)
        (clautolisp.autolisp-runtime.internal::*autolisp-support-paths*
          clautolisp.autolisp-runtime.internal::*autolisp-support-paths*))
    ;; the RUN-FRAME half: a sentinel must be replaced by a real
    ;; classification, which is what the alfe backend never did.
    (let ((sentinel (list :not-a-real-environment)))
      (setf clautolisp.pathname-mapping:*run-environment* sentinel)
      (clautolisp.autolisp-runtime:synchronize-process-environment)
      (is (not (eq sentinel clautolisp.pathname-mapping:*run-environment*))))
    ;; the CWD half: current directory and support paths follow the live
    ;; process, not the directory the image was dumped in.
    (let ((cwd (uiop:getcwd)))
      (clautolisp.autolisp-runtime:synchronize-process-environment)
      (is (equal (namestring cwd)
                 (namestring *default-pathname-defaults*)))
      (is (equal (namestring cwd)
                 (namestring
                  (clautolisp.autolisp-runtime:autolisp-current-directory)))))))


;;; Tests for the cross-environment path/pathname mapping layer
;;; (clautolisp-windows-pathname-mapping spec).  The synthetic frames make
;;; the Windows-only translation logic exercisable on Linux/macOS.

;; Convenience constructors -------------------------------------------------

(defun %posix () (clautolisp.pathname-mapping:identity-environment))
(defun %native ()
  (clautolisp.pathname-mapping:make-environment-for-kind
   :native-windows :home "C:/Users/pjb"))
(defun %msys2 ()
  (clautolisp.pathname-mapping:make-environment-for-kind
   :msys2 :home "/home/pjb" :install-root "C:/msys64/"))
(defun %cygwin ()
  (clautolisp.pathname-mapping:make-environment-for-kind
   :cygwin :home "/home/pjb" :install-root "C:/cygwin64/"))
(defun %wsl ()
  (clautolisp.pathname-mapping:make-environment-for-kind
   :wsl :home "/home/pjb"))

;; ---------------------------------------------------------------------------
;; W0 — identity mapping on Unix is a strict no-op
;; ---------------------------------------------------------------------------

(test pathmap-identity-map-in-is-noop
  (let ((p (%posix)))
    (dolist (s '("/tmp/x.lsp" "relative/y.lsp" "../up/z.lsp"
                 "/home/pjb/a b/c.lsp" "C:/looks/native.lsp"))
      (is (string= s (clautolisp.pathname-mapping:map-in-namestring
                      s :run p :build p))
          "identity map-in changed ~S" s))))

(test pathmap-identity-map-out-is-noop
  (let ((p (%posix)))
    (dolist (s '("/tmp/x.lsp" "relative/y.lsp" "/home/pjb/a.lsp"))
      (is (string= s (clautolisp.pathname-mapping:map-out-namestring
                      s :run p :build p))))))

(test pathmap-identity-round-trip-stable
  (let ((p (%posix)))
    (dolist (s '("/tmp/x.lsp" "relative/y.lsp" "/a/b/c.lsp"))
      (is (string= s (clautolisp.pathname-mapping:map-out-namestring
                      (clautolisp.pathname-mapping:map-in-namestring
                       s :run p :build p)
                      :run p :build p))))))

(test pathmap-identity-map-in-returns-pathname
  (let ((p (%posix)))
    (is (typep (clautolisp.pathname-mapping:map-in "/tmp/x.lsp" :run p :build p)
               'pathname))))

(test pathmap-posix-is-identity-environment
  (is (clautolisp.pathname-mapping:identity-environment-p (%posix)))
  ;; The WSL trap: WSL is NOT the identity environment (spec §1.1).
  (is (not (clautolisp.pathname-mapping:identity-environment-p (%wsl)))))

(test pathmap-mingw-under-msys2-renders-native
  ;; Regression (Windows/MSYS2 runner, 2026-08-07): a mingw SBCL launched
  ;; under an MSYS2 shell classifies :msys2 (MSYSTEM is set) but its
  ;; (truename "/") is "C:/" — it opens NATIVE C:/… paths, not the /c/…
  ;; mount form. %detect-environment now forces :drive-letter rendering in
  ;; that case. Simulate it by forcing native rendering on an :msys2 frame
  ;; that (like the real mingw CL) reports a native home, and assert the CL
  ;; sees native paths while ~ is still expanded (map-in is NOT a blind
  ;; identity). Before the fix, map-in rewrote C:/…run.lsp -> /c/…run.lsp
  ;; and LOAD/OPEN of absolute paths failed.
  (is (clautolisp.pathname-mapping::%cl-renders-native-drive-paths-p "C:/"))
  (is (clautolisp.pathname-mapping::%cl-renders-native-drive-paths-p "C:\\"))
  (is (not (clautolisp.pathname-mapping::%cl-renders-native-drive-paths-p "/")))
  (let ((e (clautolisp.pathname-mapping::%force-native-drive-style
            (clautolisp.pathname-mapping:make-environment-for-kind
             :msys2 :home "C:/msys64/home/pjb"))))
    (is (eq :drive-letter (clautolisp.pathname-mapping:menv-drive-style e)))
    (is (null (clautolisp.pathname-mapping:menv-mount-table e)))
    ;; an already-native absolute path stays native (openable), NOT /c/… :
    (is (string= "C:/gitlab-runner/x/harness/run.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "C:/gitlab-runner/x/harness/run.lsp" :run e :build e)))
    ;; …yet ~ is still expanded per the frame home:
    (is (string= "C:/msys64/home/pjb/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "~/a.lsp" :run e :build e)))))

;; ---------------------------------------------------------------------------
;; W2 — run-frame classification from synthetic probe inputs
;; ---------------------------------------------------------------------------

(test pathmap-classify-plain-linux-is-posix
  (is (eq :posix (clautolisp.pathname-mapping:classify-environment-kind
                  :uname-o "GNU/Linux" :os-windows-p nil))))

(test pathmap-classify-wsl-from-proc-version
  ;; uname says Linux, os-windows-p is NIL, yet /proc/version says
  ;; Microsoft — must classify :wsl, not :posix (the §1.1 trap).
  (is (eq :wsl (clautolisp.pathname-mapping:classify-environment-kind
                :uname-o "GNU/Linux"
                :os-windows-p nil
                :proc-version
                "Linux version 5.15.0-microsoft-standard-WSL2"))))

(test pathmap-classify-wsl-from-osrelease
  (is (eq :wsl (clautolisp.pathname-mapping:classify-environment-kind
                :osrelease "5.15.90.1-microsoft-standard-WSL2"))))

(test pathmap-classify-msys2-from-msystem
  (is (eq :msys2 (clautolisp.pathname-mapping:classify-environment-kind
                  :msystem "MINGW64" :os-windows-p t))))

(test pathmap-classify-cygwin-from-ostype
  (is (eq :cygwin (clautolisp.pathname-mapping:classify-environment-kind
                   :ostype "cygwin" :os-windows-p t))))

(test pathmap-classify-native-windows
  (is (eq :native-windows (clautolisp.pathname-mapping:classify-environment-kind
                           :os-windows-p t))))

(test pathmap-standard-drive-mount-prefixes
  (is (string= "/mnt/" (clautolisp.pathname-mapping:standard-drive-mount-prefix :wsl)))
  (is (string= "/cygdrive/" (clautolisp.pathname-mapping:standard-drive-mount-prefix :cygwin)))
  (is (string= "/" (clautolisp.pathname-mapping:standard-drive-mount-prefix :msys2)))
  (is (null (clautolisp.pathname-mapping:standard-drive-mount-prefix :native-windows))))

;; ---------------------------------------------------------------------------
;; W3 — non-identity translation across (build x run) pairs
;; ---------------------------------------------------------------------------

(defun %round-trips (run build s)
  "map-out(map-in(s)) == canonical form of S in the RUN frame (spec §6)."
  (let ((expected (clautolisp.pathname-mapping:from-canonical
                   (clautolisp.pathname-mapping:to-canonical s run) run)))
    (string= expected
             (clautolisp.pathname-mapping:map-out-namestring
              (clautolisp.pathname-mapping:map-in-namestring s :run run :build build)
              :run run :build build))))

(test pathmap-msys2-run-native-build
  (let ((run (%msys2)) (build (%native)))
    (is (string= "C:/Users/pjb/x.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "/c/Users/pjb/x.lsp" :run run :build build)))
    (is (%round-trips run build "/c/Users/pjb/x.lsp"))))

(test pathmap-native-run-msys2-build
  (let ((run (%native)) (build (%msys2)))
    (is (string= "/c/Users/pjb/x.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "C:/Users/pjb/x.lsp" :run run :build build)))
    (is (%round-trips run build "C:/Users/pjb/x.lsp"))))

(test pathmap-wsl-run-native-build
  (let ((run (%wsl)) (build (%native)))
    (is (string= "C:/work/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "/mnt/c/work/a.lsp" :run run :build build)))
    (is (%round-trips run build "/mnt/c/work/a.lsp"))))

(test pathmap-native-run-wsl-build
  (let ((run (%native)) (build (%wsl)))
    (is (string= "/mnt/c/work/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "C:/work/a.lsp" :run run :build build)))
    (is (%round-trips run build "C:/work/a.lsp"))))

(test pathmap-cygwin-native-both-ways
  (let ((cyg (%cygwin)) (native (%native)))
    (is (string= "C:/t/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "/cygdrive/c/t/a.lsp" :run cyg :build native)))
    (is (%round-trips cyg native "/cygdrive/c/t/a.lsp"))
    (is (%round-trips native cyg "C:/t/a.lsp"))))

(test pathmap-msys2-install-root-remap
  ;; The MSYS2 POSIX root / is a real directory C:/msys64/ seen from
  ;; native Windows (spec table row 5).
  (let ((msys2 (%msys2)) (native (%native)))
    (is (string= "C:/msys64/home/pjb/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "/home/pjb/a.lsp" :run msys2 :build native)))
    (is (string= "/home/pjb/a.lsp"
                 (clautolisp.pathname-mapping:map-out-namestring
                  "C:/msys64/home/pjb/a.lsp" :run msys2 :build native)))))

(test pathmap-home-expansion-per-run-frame
  ;; ~ resolves per the RUN frame's home (spec §6).
  (let ((native (%native)) (msys2 (%msys2)))
    (is (string= "/c/Users/pjb/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "~/a.lsp" :run native :build msys2)))))

(test pathmap-unc-preserved
  (let ((native (%native)) (msys2 (%msys2)))
    (is (string= "//server/share/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "//server/share/a.lsp" :run native :build msys2)))))

(test pathmap-mixed-separators-normalised
  ;; A native path with backslashes must still canonicalise (spec §6).
  (let ((native (%native)) (msys2 (%msys2)))
    (is (string= "/c/work/sub/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "C:\\work\\sub\\a.lsp" :run native :build msys2)))))

(test pathmap-unmappable-path-signals
  ;; A WSL rootfs path (/home/...) has no drive mount, so it cannot be
  ;; rendered as a native drive path — explicit error, not a wrong file
  ;; (spec §6).
  (let ((wsl (%wsl)) (native (%native)))
    (fiveam:signals clautolisp.pathname-mapping:unmappable-path
      (clautolisp.pathname-mapping:map-in-namestring
       "/home/pjb/a.lsp" :run wsl :build native))))

(test pathmap-already-canonical-under-posix-run-still-mapped
  ;; A C:/... string under a POSIX-rooted run frame is still mapped to the
  ;; build frame; never assume "looks native => pass through" (spec §6).
  (let ((msys2 (%msys2)) (wsl (%wsl)))
    (is (string= "/mnt/c/x/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "C:/x/a.lsp" :run msys2 :build wsl)))))

;;; --- live mount tables ----------------------------------------------------
;;;
;;; The conventional table (/cygdrive/c, /c, /mnt/c, a supplied install
;;; root) is right on a DEFAULT install and wrong on any machine whose
;;; owner moved something. cygwin and msys2 state the truth in /etc/fstab,
;;; WSL states it through `mount'.
;;;
;;; Acquisition and parsing are separate on purpose: these tests exercise
;;; the formats as text, so they run on a host that has neither.

(defun %fstab-pairs (entries)
  (mapcar (lambda (e)
            (cons (clautolisp.pathname-mapping:mount-frame-prefix e)
                  (clautolisp.pathname-mapping:mount-canonical-prefix e)))
          entries))

(test pathmap-fstab-parses-an-msys2-table
  "The two leading fields are (Windows path, POSIX mount point), which is
exactly (canonical-prefix, frame-prefix)."
  (let ((entries (clautolisp.pathname-mapping:parse-fstab-mount-entries
                  (format nil "# comment~%C:/msys64 / ntfs binary,noacl,auto 0 0~%~
D:/shared /work ntfs binary 0 0~%"))))
    (is (equal '(("/" . "C:/msys64/") ("/work/" . "D:/shared/"))
               (%fstab-pairs entries)))))

(test pathmap-fstab-skips-pseudo-filesystems
  "An fstab also lists entries that name no physical Windows path — none,
cygdrive, proc. They cannot be a canonical prefix, so they are dropped
rather than turned into a bogus mapping."
  (let ((entries (clautolisp.pathname-mapping:parse-fstab-mount-entries
                  (format nil "none /cygdrive cygdrive binary,posix=0 0 0~%~
proc /proc proc binary 0 0~%C:/cygwin64 / ntfs binary 0 0~%"))))
    ;; The install root maps / to where cygwin actually lives — which is
    ;; the whole point of reading fstab instead of assuming C:/.
    (is (equal '(("/" . "C:/cygwin64/")) (%fstab-pairs entries)))))

(test pathmap-fstab-decodes-octal-escapes
  "fstab escapes a space as \\040 — which is exactly what a path under
\"Program Files\" needs, so this is not a corner case."
  (let ((entries (clautolisp.pathname-mapping:parse-fstab-mount-entries
                  "C:/Program\\040Files/msys64 /opt ntfs binary 0 0")))
    (is (equal '(("/opt/" . "C:/Program Files/msys64/"))
               (%fstab-pairs entries)))))

(test pathmap-fstab-tolerates-junk
  "A missing, empty or malformed fstab yields no entries rather than an
error: the mapping layer must still start."
  (is (null (clautolisp.pathname-mapping:parse-fstab-mount-entries "")))
  (is (null (clautolisp.pathname-mapping:parse-fstab-mount-entries
             (format nil "#only a comment~%~%   ~%"))))
  (is (null (clautolisp.pathname-mapping:parse-fstab-mount-entries "onefield"))))

(test pathmap-mount-output-keeps-only-windows-filesystems
  "Under WSL only 9p and drvfs are Windows filesystems; ext4, proc and
tmpfs are the distro's own and have no canonical Windows form."
  (let ((entries (clautolisp.pathname-mapping:parse-mount-command-entries
                  (format nil "C:\\ on /mnt/c type 9p (rw,dirsync)~%~
D: on /mnt/d type drvfs (rw)~%~
/dev/sdc on / type ext4 (rw)~%proc on /proc type proc (rw)~%"))))
    ;; WSL2 shows the C: drive as 9p and extra drives as drvfs; both are
    ;; Windows filesystems and both must be kept. ext4 and proc must not.
    (is (equal '(("/mnt/c/" . "C:/") ("/mnt/d/" . "D:/")) (%fstab-pairs entries))
        "expected the 9p and drvfs drives only; got ~S" (%fstab-pairs entries))))

(test pathmap-mount-output-tolerates-junk
  (is (null (clautolisp.pathname-mapping:parse-mount-command-entries "")))
  (is (null (clautolisp.pathname-mapping:parse-mount-command-entries "garbage line"))))

(test pathmap-live-mount-entries-never-signals
  "Called during environment detection, so it must degrade rather than
prevent the layer from starting. On this (POSIX) host there is nothing to
read, and that is a valid answer."
  (is (null (clautolisp.pathname-mapping:live-mount-entries :posix)))
  (is (listp (clautolisp.pathname-mapping:live-mount-entries :msys2)))
  (is (listp (clautolisp.pathname-mapping:live-mount-entries :wsl))))

;;; --- build/run detection split (windows-msys-paths-in-autolisp-load) ------
;;;
;;; The mingw-SBCL-under-MSYS2 CI runner: MSYSTEM is set (classifies
;;; :msys2) and (truename "/") is a drive path, so the host CL opens
;;; NATIVE C:/… paths while make hands the program /c/… paths ($(CURDIR)
;;; in MSYS form). These drive the internal %DETECT-ENVIRONMENT with the
;;; runner's probe inputs injected, so the (build x run) split is
;;; verifiable on a Linux host that cannot itself be that environment.

(defun %mingw-under-msys2-detect (tag)
  "%DETECT-ENVIRONMENT as it would resolve on the mingw-under-MSYS2 runner:
MSYSTEM set, os-windows-p true, (truename \"/\") a drive path, no live
mount file to read."
  (clautolisp.pathname-mapping::%detect-environment
   tag
   :inputs (list :msystem "UCRT64" :ostype nil :uname-o nil
                 :proc-version nil :osrelease nil :os-windows-p t)
   :root-truename "C:/msys64/"
   :home "C:/msys64/home/pjb"
   :live nil))

(test pathmap-detect-build-native-run-keeps-mount-under-mingw
  ;; The FIX: the native-drive-style override is BUILD-only. The build
  ;; frame renders native (the CL opens C:/…); the run frame stays a
  ;; :posix-mount MSYS2 frame so the user's /c/… paths translate. Before
  ;; the fix both frames were forced native and /c/… became UNMAPPABLE.
  (let ((build (%mingw-under-msys2-detect :build))
        (run   (%mingw-under-msys2-detect :run)))
    (is (eq :drive-letter (clautolisp.pathname-mapping:menv-drive-style build)))
    (is (null (clautolisp.pathname-mapping:menv-drive-mount-prefix build)))
    (is (eq :posix-mount (clautolisp.pathname-mapping:menv-drive-style run)))
    (is (string= "/" (clautolisp.pathname-mapping:menv-drive-mount-prefix run)))
    ;; End to end: a /c/… path the program computes maps in to the native
    ;; C:/… the mingw CL can open.
    (is (string= "C:/Users/pjb/schms/tests/t.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "/c/Users/pjb/schms/tests/t.lsp" :run run :build build)))
    ;; …and a /v/… path on another drive maps just the same.
    (is (string= "V:/data/a.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "/v/data/a.lsp" :run run :build build)))
    ;; A native C:/… path the harness passes still stays native (the
    ;; original override's intent, preserved without collapsing the run
    ;; frame).
    (is (string= "C:/Users/pjb/schms/tests/t.lsp"
                 (clautolisp.pathname-mapping:map-in-namestring
                  "C:/Users/pjb/schms/tests/t.lsp" :run run :build build)))
    ;; map-out renders a host path back in the user's /c/… frame, so a
    ;; findfile result re-loads through map-in without loss.
    (is (string= "/c/Users/pjb/schms/tests/t.lsp"
                 (clautolisp.pathname-mapping:map-out-namestring
                  "C:/Users/pjb/schms/tests/t.lsp" :run run :build build)))))

(test pathmap-posix-host-does-not-invent-drives
  ;; Acceptance: on a genuine POSIX host, /c/foo and /v/bar are ordinary
  ;; directories, NOT Windows drives — the identity environment leaves
  ;; them untouched (no universal "leading letter => drive" rewrite).
  (let ((p (%posix)))
    (dolist (s '("/c/foo" "/v/bar/baz.lsp" "/mnt/c/x" "/usr/local/lib"))
      (is (string= s (clautolisp.pathname-mapping:map-in-namestring
                      s :run p :build p))
          "POSIX identity map-in changed ~S" s))))

(test present-file-of-a-file-being-deleted
  "While another thread creates and deletes the file, it is there or not, without
an error. SBCL's PROBE-FILE signals one thousands of times in this time."
  (let* ((path (merge-pathnames (format nil "vanishing-~36R.txt"
                                        (random (expt 36 10) (make-random-state t)))
                                (uiop:temporary-directory)))
         (stop nil)
         (writer (bordeaux-threads:make-thread
                  (lambda ()
                    (loop until stop
                          do (with-open-file (out path :direction :output
                                                       :if-exists :supersede)
                               (write-char #\x out))
                             (ignore-errors (delete-file path)))))))
    (unwind-protect
         (is (eq :no-error
                 (handler-case
                     (loop with end = (+ (get-internal-real-time)
                                         (floor internal-time-units-per-second 2))
                           while (< (get-internal-real-time) end)
                           do (clautolisp.pathname-mapping:present-file path)
                           finally (return :no-error))
                   ;; Windows can also refuse a look at such a file
                   (file-error () :no-error)
                   (error (condition) (princ-to-string condition)))))
      (setf stop t)
      (bordeaux-threads:join-thread writer)
      (ignore-errors (delete-file path)))
    (is (null (clautolisp.pathname-mapping:present-file path)))
    (is (not (null (clautolisp.pathname-mapping:present-file
                    (uiop:temporary-directory)))))
    (fiveam:signals error (clautolisp.pathname-mapping:present-file nil))))
