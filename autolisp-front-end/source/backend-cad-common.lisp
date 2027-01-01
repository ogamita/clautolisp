;;;; autolisp-front-end/source/backend-cad-common.lisp
;;;;
;;;; Shared helpers used by both CAD backends (BricsCAD + AutoCAD).
;;;; Specified implicitly by alfe-backend-bricscad.issue and
;;;; alfe-backend-autocad.issue — both tickets share the same
;;;; protocol-driven shape, so the common bits live here to keep
;;;; the per-backend files focused on platform specifics.

(defpackage #:alfe.backend.cad-common
  (:use #:cl)
  (:import-from #:clautolisp.pathname-mapping #:present-file)
  (:import-from #:alfe.error
                #:backend-not-available
                #:backend-bootstrap-error
                #:backend-protocol-error
                #:backend-eval-error)
  (:import-from #:alfe.backend
                #:make-eval-result
                #:write-key-value-file
                #:read-key-value-file
                #:key-value)
  (:import-from #:alfe.logging
                #:log-debug
                #:log-verbose
                #:log-warn)
  (:export ;; OS detection
           #:host-os
           #:*host-os-override*
           #:macos-p
           #:linux-p
           #:windows-p
           ;; interactive-desktop (GUI) availability for COM automation
           #:gui-availability
           #:windows-gui-state
           #:print-gui-availability
           #:announce-gui-availability
           #:*gui-availability-override*
           ;; binary discovery
           #:env-binary
           #:native-windows-path
           #:first-existing
           #:windows-program-files-roots
           #:windows-glob-existing-files
           #:vbs-escape
           #:applescript-escape
           #:cad-com-mode
           #:check-com-attach-pid
           ;; runtime LSP discovery
           #:discover-runtime-lsp
           #:discover-bootstrap-lsp
           #:require-runtime-assets
           #:installation-prefixes
           #:alfe-executable-p
           #:asset-search-candidates
           #:*executable-pathname-function*
           #:*vendored-asset-system*
           #:*runtime-lsp-fallback-paths*
           #:*bootstrap-lsp-fallback-paths*
           ;; protocol-driven eval-plan
           #:drive-protocol-actions
           #:*detached-resume-function*
           #:*detached-show-function*
           #:finish-detached-driver
           #:com-detached-show
           #:com-detached-resume
           #:run-session-client
           ;; launcher liveness during the READY wait
           #:launcher-exit-code
           #:launcher-alive-or-clean-p
           #:launcher-state-description
           #:engine-never-started-p
           #:ready-timeout-diagnosis
           #:launcher-failure-details
           #:kill-engine-process
           #:cad-argument-path
           ;; the engine's console, captured to files (never an undrained pipe)
           #:console-capture
           #:console-capture-p
           #:make-console-capture
           #:console-capture-stdout-path
           #:console-capture-stderr-path
           #:console-capture-launch-keys
           #:console-capture-text
           #:process-console-text
           ;; plug-in support: launcher script slots, launch options
           #:expand-plugin-slots
           #:launcher-lines
           #:script-lines-scr-text
           #:refuse-script-lines-outside-batch
           #:*cad-script-lines-timeout*
           #:call-launcher
           ;; CAD program discovery + denotation (backend selection)
           #:cad-program
           #:cad-program-kind
           #:cad-program-version
           #:cad-program-locale
           #:cad-program-path
           #:cad-program-denotation
           #:discover-cad-programs
           #:autocad-release-in-path
           #:print-cad-programs
           #:resolve-cad-denotation
           ;; -Efile forwarded to the CAD's own OPEN
           #:cad-file-encoding-plan
           #:cad-open-write-ccs
           ;; the CAD's own command-history log (--cad-log, -Elog)
           #:cad-log-files
           #:cad-log-decode-encoding
           #:decode-cad-log-octets
           #:collect-cad-log
           ;; a CAD crash's evidence (alfe-cad-crash-report-collection)
           #:record-cad-launch
           #:collect-cad-crash-evidence
           ;; what a CAD leaves behind; the dedicated-runner preflight
           #:end-cad-leftovers
           #:close-cad-frame
           #:dedicated-runner-preflight))

(in-package #:alfe.backend.cad-common)

;;; --- OS detection -------------------------------------------------

(defvar *host-os-override* nil
  "When non-NIL, forces HOST-OS to return this keyword (:macos / :linux /
:windows) instead of the compile-time detection. Its only purpose is to
let tests exercise a platform-specific launch path — e.g. the Windows
`/Automation' batch argv (alfe-bricscad-batch-hidden-ui) — from a host of
a different OS. NIL in production; never bound outside the test suite.")

(defun host-os ()
  "Return one of :macos :linux :windows :unknown. The detection only
looks at compile-time *features*; UIOP exposes a similar helper but
its name differs across versions, and we don't need uiop's full
matrix here. *HOST-OS-OVERRIDE*, when set, wins (tests only)."
  (or *host-os-override*
      (cond
        #+darwin                   ((or :macos))
        #+(and unix (not darwin))  ((or :linux))
        #+(or win32 windows mswindows)
                                   ((or :windows))
        (t                          :unknown))))

(defun macos-p ()   (eq (host-os) :macos))
(defun linux-p ()   (eq (host-os) :linux))
(defun windows-p () (eq (host-os) :windows))

;;; --- interactive-desktop (GUI) availability -----------------------
;;;
;;; COM automation of a GUI CAD (`--mode automation') needs a LIVE
;;; interactive Windows desktop. When the runner's session is
;;; disconnected -- locked, "switch user", the console handed back to
;;; the login screen, or an RDP client that detached without logging
;;; off -- automation FAILS or hangs while a headless run
;;; (accoreconsole, `--mode batch') keeps working. This is the
;;; difference seen between benchmark:autocad:windows (COM, died after
;;; 2 of 7 benchmarks) and benchmark:bricscad:windows (batch, all 7) on
;;; the same runner. See
;;; autocad-com-fails-in-disconnected-windows-session.

(defvar *gui-availability-override* nil
  "When non-NIL, a keyword forcing WINDOWS-GUI-STATE's verdict
(:available / :locked / :disconnected / :unknown) instead of querying the
OS. Tests only; NIL in production.")

(defparameter +gui-probe-powershell+
  (concatenate
   'string
   "$ErrorActionPreference='SilentlyContinue';"
   "try{Add-Type -Namespace AlfeGui -Name Wts -MemberDefinition '"
   "[DllImport(\"wtsapi32.dll\")] public static extern bool WTSQuerySessionInformation(System.IntPtr h,uint s,int c,out System.IntPtr b,out uint n);"
   "[DllImport(\"wtsapi32.dll\")] public static extern void WTSFreeMemory(System.IntPtr p);'}catch{};"
   "$sid=(Get-Process -Id $PID).SessionId;$state=-1;"
   "try{$b=[IntPtr]::Zero;$n=0;"
   "if([AlfeGui.Wts]::WTSQuerySessionInformation([IntPtr]::Zero,$sid,8,[ref]$b,[ref]$n)){"
   "$state=[System.Runtime.InteropServices.Marshal]::ReadInt32($b);[AlfeGui.Wts]::WTSFreeMemory($b)}}catch{};"
   "$locked=@(Get-Process -Name LogonUI -ErrorAction SilentlyContinue).Count -gt 0;"
   "Write-Output ('GUIPROBE state=' + $state + ' locked=' + $locked)")
  "A PowerShell script printing `GUIPROBE state=<int> locked=<True|False>'.
state is the WTS connect state (0 = Active); locked is whether the secure
desktop (LogonUI.exe) is up. Both are locale-independent -- unlike qwinsta
text, whose STATE column is translated (Actif/Deconnecte on a French host).")

(defun %gui-run-capturing (command-list)
  "Run COMMAND-LIST and return its stdout string, or NIL. Never signals:
a diagnostic must not become the thing that fails a run."
  (ignore-errors
   (uiop:run-program command-list
                     :output :string :error-output nil
                     :external-format :latin-1
                     :ignore-error-status t)))

(defun %integer-after (text marker)
  "The (possibly negative) integer immediately after MARKER in TEXT, or NIL."
  (let ((p (search marker text)))
    (when p
      (let* ((start (+ p (length marker)))
             (end start))
        (when (and (< end (length text)) (char= (char text end) #\-))
          (incf end))
        (loop while (and (< end (length text)) (digit-char-p (char text end)))
              do (incf end))
        (ignore-errors (parse-integer text :start start :end end))))))

(defun windows-gui-state ()
  "Probe the interactive Windows session. Return
(values AVAILABLE KEYWORD DETAIL): AVAILABLE is T, NIL or :unknown;
KEYWORD is :available / :locked / :disconnected / :unknown; DETAIL is a
short human string. AVAILABLE is T only when the session is connected
(WTS state Active) AND not locked -- the condition COM automation needs.
Unknown is never reported as unavailable: ignorance must not manufacture a
failure."
  (when *gui-availability-override*
    (let ((kw *gui-availability-override*))
      (return-from windows-gui-state
        (values (case kw (:available t) ((:locked :disconnected) nil) (t :unknown))
                kw (format nil "override ~(~A~)" kw)))))
  (let ((out (%gui-run-capturing
              (list "powershell" "-NoProfile" "-ExecutionPolicy" "Bypass"
                    "-Command" +gui-probe-powershell+))))
    (if (and out (search "GUIPROBE" out))
        (let ((state (%integer-after out "state="))
              (locked (search "locked=True" out)))
          (cond
            (locked
             (values nil :locked
                     (format nil "LogonUI up (locked / login screen)~@[; connect-state=~A~]" state)))
            ((eql state 0)
             (values t :available "connect-state=Active, unlocked"))
            ((and (integerp state) (> state 0))
             (values nil :disconnected
                     (format nil "connect-state=~A (not Active)" state)))
            (t
             (values :unknown :unknown "WTS query returned no usable state"))))
        ;; Fallback when PowerShell/WTS could not be reached: LogonUI via
        ;; tasklist (the image name is not localized). It catches the locked
        ;; case; a plain disconnect it cannot see, so that is :unknown.
        (let ((tl (%gui-run-capturing
                   '("tasklist" "/FI" "IMAGENAME eq LogonUI.exe" "/NH"))))
          (cond
            ((and tl (search "LogonUI" tl))
             (values nil :locked "LogonUI present (login / lock screen)"))
            (t
             (values :unknown :unknown
                     "could not query session state (no PowerShell/WTS)")))))))

(defun gui-availability ()
  "Return (values AVAILABLE KEYWORD DETAIL) for whether an interactive desktop
is available for COM/GUI automation. On non-Windows hosts the question does
not apply -- alfe automation is a Windows/COM concept -- so returns
(values T :not-applicable ...). On Windows, see WINDOWS-GUI-STATE."
  (if (windows-p)
      (windows-gui-state)
      (values t :not-applicable
              (format nil "~(~A~): COM/GUI automation is Windows-specific; batch modes need no GUI"
                      (host-os)))))

(defun print-gui-availability (&optional (stream *standard-output*))
  "Print the --probe-gui report to STREAM."
  (multiple-value-bind (available keyword detail) (gui-availability)
    (let ((headline (ecase keyword
                      (:available      "AVAILABLE")
                      (:locked         "NOT AVAILABLE (locked / login screen)")
                      (:disconnected   "NOT AVAILABLE (session disconnected)")
                      (:unknown        "UNKNOWN")
                      (:not-applicable "n/a (not Windows)")))
          (autoverdict (case available
                         ((t)   "expected to work")
                         ((nil) "expected to FAIL or hang")
                         (t     "uncertain"))))
      (format stream "~&GUI availability: ~A~%" headline)
      (format stream "  host OS   : ~(~A~)~%" (host-os))
      (format stream "  detail    : ~A~%" detail)
      (format stream "  --mode automation (COM)     : ~A~%" autoverdict)
      (format stream "  --mode batch (headless)     : always OK (no GUI needed)~%"))))

(defun announce-gui-availability (label variant)
  "Under --verbose, emit a conspicuous message about interactive-desktop
availability when VARIANT is :automation (COM), which needs a live desktop.
LABEL names the backend for the log line. A no-op off Windows or off
automation. Gated on --verbose via LOG-VERBOSE, per the intent that this
be a heads-up rather than a hard gate; CAD CI runs pass --debug (=> verbose)
so it is visible there."
  (when (and (eq variant :automation) (windows-p))
    (multiple-value-bind (available keyword detail) (gui-availability)
      (declare (ignore available))
      (if (eq keyword :available)
          (log-verbose "~A: interactive desktop AVAILABLE for COM automation (~A)"
                       label detail)
          (log-verbose
           "~%============================================================~%~
              ~A: COM automation needs a live interactive desktop, and~%~
              it is ~A.~%  ~A~%~
              COM/GUI automation is likely to FAIL or hang in this state.~%~
              Keep the session connected and unlocked, or use --mode batch~%~
              (headless: accoreconsole for AutoCAD) which needs no GUI.~%~
              ============================================================"
           label
           (ecase keyword
             (:locked       "NOT AVAILABLE (locked / at the login screen)")
             (:disconnected "NOT AVAILABLE (session disconnected)")
             (:unknown      "of UNKNOWN availability"))
           detail)))))

;;; --- binary discovery helpers ------------------------------------

(defun native-windows-path (value)
  "VALUE with an MSYS / Cygwin drive spelling made native: /c/x and
/cygdrive/c/x become C:/x. A native SBCL or CCL on Windows cannot open
the MSYS spelling, which is the one an MSYS2 shell gives
(alfe-cad-exe-env-msys-path-ignored). Any other VALUE is returned as is."
  (flet ((drive (letter rest)
           (format nil "~:@(~C~):~A" letter (if (plusp (length rest)) rest "/"))))
    (cond
      ((and (>= (length value) 2)
            (char= (char value 0) #\/)
            (alpha-char-p (char value 1))
            (or (= (length value) 2) (char= (char value 2) #\/)))
       (drive (char value 1) (subseq value 2)))
      ((and (> (length value) 10)
            (string-equal "/cygdrive/" value :end2 10)
            (alpha-char-p (char value 10))
            (or (= (length value) 11) (char= (char value 11) #\/)))
       (drive (char value 10) (subseq value 11)))
      (t value))))

(defun env-binary (name &key backend)
  "The path the environment variable NAME names, when it is set and the
file exists; on Windows an MSYS / Cygwin spelling (/c/..., /cygdrive/c/...)
is made native first (NATIVE-WINDOWS-PATH). NIL when NAME is unset or
empty. When it is set but names no file: NIL, unless BACKEND is given --
the `$<BACKEND>_EXE' overrides -- in which case BACKEND-NOT-AVAILABLE
(:no-binary) names the variable: running another program than the one
asked for, silently, is worse than stopping
(alfe-cad-exe-env-msys-path-ignored)."
  (let ((value (uiop:getenv name)))
    (when (and value (plusp (length value)))
      (let ((path (if (windows-p) (native-windows-path value) value)))
        (cond ((present-file path) path)
              (backend
               (error 'backend-not-available
                      :backend backend
                      :code :no-binary
                      :message (format nil "$~A is set to ~S, which names no file~@[ (read as ~S)~]."
                                       name value (and (string/= path value) path))
                      :details (list :variable name :value value :path path)))
              (t nil))))))

(defun first-existing (candidates)
  "Return the first candidate path that exists on disk, or NIL when
none do. CANDIDATES may contain NIL entries (the caller often
splices optional env-var values); those are skipped silently."
  (dolist (candidate candidates)
    (when (and candidate
               (probe-file candidate))
      (return-from first-existing (namestring (truename candidate)))))
  nil)

(defparameter *windows-program-files-env-vars*
  '("ProgramW6432" "ProgramFiles" "ProgramFiles(x86)")
  "Environment variables that typically point at Windows program-
installation roots. The order prefers the native 64-bit tree, then
the generic tree, then the 32-bit compatibility tree.")

(defun windows-program-files-roots ()
  "Return the distinct existing Program Files roots advertised by the
current environment. The result is a list of directory pathnames in
search order, suitable for MERGE-PATHNAMES-based globbing on native
Windows Lisp images."
  (let ((seen (make-hash-table :test #'equal))
        (roots '()))
    (dolist (name *windows-program-files-env-vars* (nreverse roots))
      (let ((value (uiop:getenv name)))
        (when (and value (plusp (length value)))
          (let* ((root (ignore-errors
                         (uiop:ensure-directory-pathname
                          (uiop:parse-native-namestring value))))
                 (namestring (and root (probe-file root)
                                  (namestring (truename root)))))
            (when (and namestring
                       (not (gethash namestring seen)))
              (setf (gethash namestring seen) t)
              (push (uiop:ensure-directory-pathname namestring) roots))))))))

(defun windows-glob-existing-files (relative-globs &key
                                                    (roots
                                                      (windows-program-files-roots)))
  "Expand each RELATIVE-GLOBS pattern under every directory in ROOTS
and return the existing matches as absolute namestrings. RELATIVE-GLOBS
uses forward-slash separators and may contain `*' wildcards in any
path segment, which keeps the callers readable on both native Windows
and MSYS/MinGW-hosted Lisp images."
  (loop for root in roots
        append (loop for relative-glob in relative-globs
                     append (mapcar #'namestring
                                    (directory
                                     (merge-pathnames relative-glob root))))))

;;; --- string escapers for emitted bridge scripts ------------------

(defun vbs-escape (string)
  "Escape STRING for inclusion in a VBScript double-quoted literal.
Per the spec's escape_vbs_string helper: double internal quotes,
leave backslashes alone (Windows paths embed them verbatim)."
  (with-output-to-string (out)
    (loop for ch across string
          do (case ch
               (#\" (write-string "\"\"" out))
               (t   (write-char ch out))))))

;;; --- launch a new CAD, or attach to a running one ---------------------

(defun cad-com-mode (cli-options env-var)
  "The COM mode of a Windows automation bridge: \"launch\" (CreateObject: a
NEW instance), \"attach\" (GetObject: the running one, or fail) or \"auto\"
(attach when one runs, else launch).

LAUNCHING IS THE DEFAULT (alfe-cad-launch-new-by-default, pjb 2026-10-23).
It used to be \"auto\", and a batch run then worked inside whatever CAD was
open -- somebody's session, or a leftover of an earlier CI job stuck on a
dialog. --backend launch / attach decide; without either, ENV-VAR
($AUTOCAD_COM_MODE / $BRICSCAD_COM_MODE) may still name one of the three
modes, and anything else means \"launch\"."
  (case (and cli-options
             (clautolisp.autolisp-cli:cli-options-backend-variant cli-options))
    (:attach "attach")
    (:launch "launch")
    (t (let ((env (string-downcase (or (uiop:getenv env-var) ""))))
         (if (member env '("launch" "attach" "auto") :test #'string=)
             env
             "launch")))))

(defparameter +com-active-pid-ps1+
  "# Which process is the COM-registered instance of a ProgID? Emitted by alfe.
param([string] $ProgId)
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class AlfeComPid {
    [DllImport(\"user32.dll\")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
}
'@
try {
    $app = [System.Runtime.InteropServices.Marshal]::GetActiveObject($ProgId)
    $p = [uint32] 0
    [void] [AlfeComPid]::GetWindowThreadProcessId([IntPtr] [long] $app.HWND, [ref] $p)
    \"PID=$p\"
} catch { \"NONE\" }
"
  "PowerShell printing PID=<n> for the instance GetActiveObject(ProgID)
returns, or NONE. In PowerShell, not in the VBScript bridge: the
application's HWND is a LONG_PTR, a type VBScript cannot hold on x64.")

(defun com-registered-instance-pid (progid workdir &key (runner #'uiop:run-program))
  "The PID of the instance COM hands out for PROGID (GetActiveObject, which is
what the bridge's GetObject(, ProgID) gets), or NIL when none is registered or
PowerShell cannot say."
  (let ((ps1 (merge-pathnames "com-active-pid.ps1" workdir)))
    (with-open-file (out ps1 :direction :output :if-exists :supersede
                             :if-does-not-exist :create :external-format :utf-8)
      (write-string +com-active-pid-ps1+ out))
    (let ((text (ignore-errors
                 (funcall runner
                          (list "powershell" "-NoProfile" "-NonInteractive"
                                "-ExecutionPolicy" "Bypass"
                                "-File" (uiop:native-namestring ps1)
                                "-ProgId" progid)
                          :output :string :error-output nil
                          :ignore-error-status t))))
      (let ((at (and text (search "PID=" text))))
        (and at (parse-integer text :start (+ at 4) :junk-allowed t))))))

(defun check-com-attach-pid (backend-name progid pid workdir
                             &key (runner #'uiop:run-program))
  "--attach-pid PID through COM: signal BACKEND-BOOTSTRAP-ERROR unless PID is
the instance COM hands out for PROGID.

COM CANNOT REACH THE OTHER INSTANCES (probe cad-instances, BricsCAD V25,
2026-10-23): with two running, GetActiveObject keeps returning the FIRST,
the Running Object Table holds the class moniker once per instance but every
entry binds to that first one, and a saved drawing is not registered at all.
So an attach to a given PID is possible exactly when that PID is the
registered instance -- anything else is said, not silently replaced by the
wrong CAD."
  (let ((registered (com-registered-instance-pid progid workdir :runner runner)))
    (unless (eql registered pid)
      (error 'backend-bootstrap-error
             :backend backend-name
             :code :attach-pid-not-reachable
             :message
             (if registered
                 (format nil "--attach-pid ~D: COM reaches only the instance registered first for ~A, which is process ~D; process ~D cannot be attached to through COM (end the other instance, or use --attach-pid ~D)"
                         pid progid registered pid registered)
                 (format nil "--attach-pid ~D: no running instance is registered with COM for ~A"
                         pid progid))))
    registered))

(defun applescript-escape (string)
  "Escape STRING for inclusion in an AppleScript double-quoted
literal. AppleScript uses backslash escapes — backslash and double
quote both have to be escaped."
  (with-output-to-string (out)
    (loop for ch across string
          do (case ch
               (#\\ (write-string "\\\\" out))
               (#\" (write-string "\\\"" out))
               (t   (write-char ch out))))))

;;; --- runtime LSP discovery ---------------------------------------
;;;
;;; The CAD-side bootstrap involves two .lsp files, loaded in order:
;;;
;;;   1. autolisp-bootstrap.lsp  — the ~67 autolisp-* helper defuns
;;;                                 (autolisp-eval-request-form,
;;;                                  autolisp-log-err, autolisp-set-
;;;                                  status, …) ported verbatim from
;;;                                 the legacy bash wrapper.
;;;   2. autolisp-remote-io.lsp  — the file-IPC server loop, which
;;;                                 calls into the helpers from (1).
;;;
;;; Both files are shared by every CAD backend. They ship vendored under
;;; source/runtime/, `make install' copies them to
;;; <PREFIX>/share/alfe/runtime/, and $ALFE_BOOTSTRAP_LSP /
;;; $ALFE_RUNTIME_LSP override both. ASSET-SEARCH-CANDIDATES below is the
;;; one statement of the search order.

(defparameter *runtime-lsp-fallback-paths*
  '("/opt/local/share/alfe/runtime/autolisp-remote-io.lsp"
    "/usr/local/share/alfe/runtime/autolisp-remote-io.lsp"
    "/usr/share/alfe/runtime/autolisp-remote-io.lsp"
    "~/works/sncf-reseau/src/outils-autolisp/autolisp-script/runtime/autolisp-remote-io.lsp")
  "Fallback locations consulted when $ALFE_RUNTIME_LSP is unset and
the vendored copy is missing. The last entry points at the legacy
SNCF tree so developers with that checkout keep working without
configuration.")

(defparameter *bootstrap-lsp-fallback-paths*
  '("/opt/local/share/alfe/runtime/autolisp-bootstrap.lsp"
    "/usr/local/share/alfe/runtime/autolisp-bootstrap.lsp"
    "/usr/share/alfe/runtime/autolisp-bootstrap.lsp")
  "Fallback locations for autolisp-bootstrap.lsp when $ALFE_BOOTSTRAP_LSP
is unset and the vendored copy is missing. The legacy SNCF tree does
NOT ship this file standalone — the bash wrapper inlines its content
into the generated run-common.lsp at run time — so there is no
SNCF-tree fallback here (only the vendored copy + install prefixes).")

;;; --- the installation prefix of the RUNNING executable ------------
;;;
;;; An installed alfe is a dumped image: the ASDF source location it was
;;; built from need not exist on the machine it runs on, and the fixed
;;; prefixes above do not name an arbitrary Windows install. The copies
;;; `make install' puts under <PREFIX>/share/alfe/runtime/ are found from
;;; where the executable itself lives (alfe-installed-runtime-prefix-
;;; discovery.issue) -- never from the current directory, and never from
;;; the build location.

(defun executable-pathname ()
  "The truename of the running executable, or NIL when it cannot be
determined. Symlinks are resolved, so a bin/alfe link finds the tree it
points into. The implementation-specific part is this one form."
  (ignore-errors
   (let ((path #+sbcl sb-ext:*runtime-pathname*
               #+ccl (ccl::kernel-path)
               #-(or sbcl ccl) nil))
     (when path
       (truename path)))))

(defvar *executable-pathname-function* 'executable-pathname
  "Function of no argument returning the running executable's pathname.
A variable so the tests can place a pretend executable in a pretend
installation; production never rebinds it.")

(defun alfe-executable-p (exe)
  "True when EXE is an alfe program: alfe, alfe-sbcl, alfe-ccl, with or
without .exe. A development image runs as `sbcl' or `ccl', whose own
prefix (/usr, /usr/local) says nothing about where alfe's assets are --
and must not shadow the source tree's copies; the fixed fallbacks still
cover a system-wide install."
  (let ((name (and exe (pathname-name exe))))
    (and (stringp name)
         (or (string-equal name "alfe")
             (and (> (length name) 5)
                  (string-equal "alfe-" name :end2 5))))))

(defun %components-equal (a b)
  (and (= (length a) (length b))
       (every (lambda (x y) (and (stringp x) (stringp y) (string-equal x y)))
              a b)))

(defun installation-prefixes (&optional
                                (exe (funcall *executable-pathname-function*)))
  "The installation prefixes EXE can belong to, most specific first, as
directory pathnames. The prefix is only known at run time -- a release
is staged, zipped, and unpacked under any path -- and alfe's binary sits
in one of two places in it:

  <PREFIX>/libexec/.../alfe-<lisp>[.exe]
      below libexec, per platform and processor
      (libexec/clautolisp/binaries/<os>/<arch>/ today), reached through
      the bin/alfe[.cmd] trampoline, which does not pass the prefix on
  <PREFIX>/bin/alfe-<lisp>[.exe]
      the autolisp-front-end `make install' layout

Components compare case-insensitively: on Windows LIBEXEC and libexec
are the same directory. NIL when EXE is not an alfe executable."
  (when (alfe-executable-p exe)
    (let* ((dir (pathname-directory exe))
           (n (length dir))
           (prefixes '()))
      (flet ((prefix (drop)
               (make-pathname :directory (subseq dir 0 (- n drop))
                              :name nil :type nil :version nil
                              :defaults exe)))
        ;; Anywhere below a libexec directory: the prefix is its parent.
        ;; The deepest libexec wins, so a prefix that itself contains a
        ;; libexec component (/opt/libexec/x/libexec/...) still resolves.
        (let ((pos (position-if (lambda (c)
                                  (and (stringp c) (string-equal c "libexec")))
                                dir :from-end t)))
          (when (and pos (> pos 0) (< pos (1- n)))
            (push (prefix (- n pos)) prefixes)))
        (when (and (> n 1)
                   (stringp (car (last dir)))
                   (string-equal (car (last dir)) "bin"))
          (push (prefix 1) prefixes)))
      (nreverse prefixes))))

(defun installed-asset-paths (basename)
  "<PREFIX>/share/alfe/runtime/BASENAME for every prefix the running
executable can belong to."
  (mapcar (lambda (prefix)
            (merge-pathnames
             (make-pathname :directory '(:relative "share" "alfe" "runtime")
                            :name (pathname-name basename)
                            :type (pathname-type basename))
             prefix))
          (installation-prefixes)))

(defvar *vendored-asset-system* "autolisp-front-end/backend-cad-common"
  "The ASDF system whose source tree holds source/runtime/. A variable so
the tests can make the source tree unavailable, as it is to an
installed executable on another machine.")

(defun asset-search-candidates (env-name basename fallback-paths)
  "Every place an asset is looked for, in precedence order, as a list of
(ORIGIN PATH), PATH a namestring:

  1. :environment  $ENV-NAME, when set and non-empty
  2. :installed    <PREFIX>/share/alfe/runtime/, from the executable
  3. :vendored     source/runtime/ in the ASDF source tree
  4. :fallback     the fixed FALLBACK-PATHS

This is also what a missing-asset error reports, so it lists candidates
that do not exist."
  (let ((env (uiop:getenv env-name))
        (vendored (ignore-errors
                   (asdf:system-relative-pathname
                    *vendored-asset-system*
                    (concatenate 'string "source/runtime/" basename)))))
    (append
     (when (and env (plusp (length env)))
       (list (list :environment env)))
     (mapcar (lambda (p) (list :installed (uiop:native-namestring p)))
             (installed-asset-paths basename))
     (when vendored
       (list (list :vendored (uiop:native-namestring vendored))))
     (mapcar (lambda (p) (list :fallback (uiop:native-namestring p)))
             fallback-paths))))

(defun %resolve-asset (env-name basename fallback-paths)
  "The first existing file among ASSET-SEARCH-CANDIDATES, as an absolute
namestring, or NIL. An $ENV-NAME naming no file is passed over, as it
always was."
  (loop for (nil path) in (asset-search-candidates env-name basename
                                                   fallback-paths)
        for found = (ignore-errors (probe-file path))
        when (and found (pathname-name found))
          do (return (namestring found))))

(defun discover-runtime-lsp ()
  "Resolve the CAD-side runtime LSP path (autolisp-remote-io.lsp):
$ALFE_RUNTIME_LSP, then the running alfe's installation prefix, then the
vendored source/runtime/ copy, then the fixed fallbacks -- see
ASSET-SEARCH-CANDIDATES. Returns an absolute namestring, or NIL."
  (%resolve-asset "ALFE_RUNTIME_LSP" "autolisp-remote-io.lsp"
                  *runtime-lsp-fallback-paths*))

(defun discover-bootstrap-lsp ()
  "Resolve the CAD-side bootstrap LSP path (autolisp-bootstrap.lsp),
which defines the autolisp-* helpers the runtime's server loop calls.
Same order as DISCOVER-RUNTIME-LSP. Returns an absolute namestring, or
NIL."
  (%resolve-asset "ALFE_BOOTSTRAP_LSP" "autolisp-bootstrap.lsp"
                  *bootstrap-lsp-fallback-paths*))

(defun require-runtime-assets (backend)
  "Resolve both CAD-side assets, or signal BACKEND-BOOTSTRAP-ERROR (code
:RUNTIME-ASSET-MISSING) naming each missing one and every path searched
for it. Returns (values RUNTIME-PATH BOOTSTRAP-PATH).

Called BEFORE anything is launched. A CAD started without them boots and
never reaches READY; the whole READY timeout (120 s on the Windows
runner) used to be spent waiting for a runtime that was never staged."
  (let ((runtime (discover-runtime-lsp))
        (bootstrap (discover-bootstrap-lsp))
        (missing '()))
    (unless bootstrap
      (push (list "autolisp-bootstrap.lsp" "ALFE_BOOTSTRAP_LSP"
                  (asset-search-candidates "ALFE_BOOTSTRAP_LSP"
                                           "autolisp-bootstrap.lsp"
                                           *bootstrap-lsp-fallback-paths*))
            missing))
    (unless runtime
      (push (list "autolisp-remote-io.lsp" "ALFE_RUNTIME_LSP"
                  (asset-search-candidates "ALFE_RUNTIME_LSP"
                                           "autolisp-remote-io.lsp"
                                           *runtime-lsp-fallback-paths*))
            missing))
    (when missing
      (setf missing (nreverse missing))
      (error 'backend-bootstrap-error
             :backend backend
             :code :runtime-asset-missing
             :message
             (format nil "~A not launched: required CAD runtime file~P not found.~
~:{~%  ~A (set $~A to override); searched:~:{~%    ~(~11A~) ~A~}~}~
~%  running executable: ~A"
                     backend (length missing)
                     missing
                     (or (funcall *executable-pathname-function*) "unknown"))
             :details (list :missing missing)))
    (values runtime bootstrap)))

;;; --- protocol-driven eval-plan ------------------------------------

(defparameter *interactive-prompt-primary*    "alfe> "
  "Prompt issued before reading a fresh top-level form in the
CAD-backed interactive REPL.")

(defparameter *interactive-prompt-continuation* "    > "
  "Continuation prompt issued when the form on the wire is not yet
balanced and the user must keep typing.")

(defparameter *interactive-quit-tokens*
  '(":quit" ":q" ":exit" "(quit)" "(exit)")
  "Lines (after trimming) that terminate the CAD-backed interactive
REPL on the alfe side without bothering to send another request.
Anything else is forwarded to the runtime verbatim. Note that the
runtime *itself* still honours (quit)/(exit) — sending those forms
through stdin.txt drives the same code path as :quit control; this
list is just a UX convenience so users can type the familiar tokens
and have the loop terminate cleanly without waiting for the runtime
round-trip.")

;;; --- G3b: transcode a codepage -l source to UTF-8+BOM for the CAD --------
;;;
;;; A CAD host cannot load a raw single-byte-codepage source portably: (load)
;;; has NO encoding argument -- it detects a UTF-8/UTF-16 BOM, else decodes with
;;; the READ-ONLY SYSCODEPAGE (macOS = MAC_ROMAN, Windows = its ANSI cp). So a
;;; cp1252 é (0xE9) native-loaded on macOS BricsCAD becomes È, and (chr 233) is
;;; no longer = the file char (cad-chr-vs-loaded-encoding). When -Esource names
;;; a codepage, alfe decodes the file with it and stages a UTF-8-WITH-BOM copy,
;;; which every platform's (load) detects (via the BOM) and decodes correctly.
;;; Unicode / unset encodings pass through unchanged. (A refinement, not needed
;;; for correctness: skip the copy when -Esource already equals the host
;;; SYSCODEPAGE -- the raw file would then load right too.)

(defun %source-encoding->babel (encoding)
  "Map a -Esource ENCODING designator to a BABEL encoding keyword, or NIL when it
is nil / :auto / a Unicode codec the CAD reads via its own BOM (no transcode
needed). babel gives the SAME codec set on SBCL and CCL, so every named codepage
is handled, not just the built-in cp1252 cascade."
  (let ((kw (ignore-errors (clautolisp.autolisp-cli:encoding-keyword encoding))))
    (case kw
      ((nil :auto :utf-8 :utf8 :utf-16 :utf-16le :utf-16be :utf16le :utf16be) nil)
      ;; babel spells the Windows codepages :cp125X, not :windows-125X.
      (:windows-1250 :cp1250) (:windows-1251 :cp1251) (:windows-1252 :cp1252)
      (:windows-1253 :cp1253) (:windows-1254 :cp1254) (:windows-1255 :cp1255)
      (:windows-1256 :cp1256) (:windows-1257 :cp1257) (:windows-1258 :cp1258)
      (t kw))))                          ; :iso-8859-*, :koi8-*, :cp125X, … pass through

(defun %read-file-octets (path)
  (with-open-file (in path :direction :input :element-type '(unsigned-byte 8))
    (let ((v (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence v in)
      v)))

(defun stage-source-as-utf8-bom (protocol-session path encoding &optional product)
  "Resolve PATH against alfe's invocation directory.  If ENCODING is a
non-Unicode codepage, decode that absolute source with babel and write a
copy into the workdir the CAD's native load reads right, returning the copy's
path for the CAD to (load); otherwise return the absolute source path itself.

The copy is UTF-8 with a BOM -- except for PRODUCT :AUTOCAD, where it is
windows-1252 without a BOM whenever the text fits: AutoCAD 2022 at LISPSYS 0
IGNORES a BOM and reads the UTF-8 bytes as cp1252 (two characters for each
accented one), and at LISPSYS 1 / 2 it reads a file that is not valid UTF-8 as
cp1252 -- so cp1252 reads right at every level (E1, job 16931781178,
encoding-situations-cli-options). Text cp1252 cannot hold keeps UTF-8 + BOM
(right at LISPSYS 1 / 2 only).

The absolutisation is required even without transcoding: CAD batch processes
run from the generated workdir, not necessarily from alfe's current directory,
so forwarding a relative -l pathname verbatim makes the CAD look in the wrong
directory."
  (let* ((absolute-path (namestring
                         (uiop:ensure-absolute-pathname path (uiop:getcwd))))
         (babel-enc (%source-encoding->babel encoding)))
    (if (null babel-enc)
      absolute-path
      (let* ((text (babel:octets-to-string (%read-file-octets absolute-path)
                                           :encoding babel-enc :errorp nil))
             (staged (merge-pathnames
                      (format nil "esrc-~A" (file-namestring (pathname path)))
                      (uiop:ensure-directory-pathname
                       (alfe.protocol.file:protocol-session-workdir
                        protocol-session)))))
        (let ((cp1252 (and (eq product :autocad)
                           (ignore-errors (babel:string-to-octets text :encoding :cp1252
                                                                       :errorp t)))))
          (if cp1252
              (with-open-file (out staged :direction :output :element-type '(unsigned-byte 8)
                                          :if-exists :supersede :if-does-not-exist :create)
                (write-sequence cp1252 out))
              (with-open-file (out staged :direction :output :external-format :utf-8
                                          :if-exists :supersede :if-does-not-exist :create)
                (write-char (code-char #xFEFF) out)   ; UTF-8 BOM -> EF BB BF
                (write-string text out)))
          (log-debug "cad-common: staged ~A ~A -> ~A (from ~A source)"
                     (if cp1252 "cp1252" "UTF-8+BOM")
                     (file-namestring (pathname absolute-path))
                     (file-namestring staged) encoding))
        (namestring (truename staged))))))

;;; --- launcher liveness during the READY wait -------------------------
;;;
;;; alfe-bricscad-automation-macos: a launcher that dies before the engine
;;; publishes READY used to be invisible — the READY wait simply ran out its
;;; whole timeout (240 s on the macOS probe) and reported a bare READY-TIMEOUT
;;; with an empty status.txt, which says nothing about WHY. The launcher's own
;;; exit code and stderr held the answer and were discarded.
;;;
;;; The subtlety is that a launcher exiting is NOT itself a failure. In
;;; automation mode the launcher is a driver, not the engine: osascript
;;; returns as soon as it has typed its keystrokes, and cscript returns once it
;;; has dispatched the COM SendCommand — both long before the CAD has loaded
;;; run-common.lsp and published READY. Only a NON-ZERO exit proves the launch
;;; failed. So we abort early on a non-zero exit and keep waiting on a clean
;;; one, which leaves the batch path (where the process IS the CAD) unchanged
;;; in every case that used to work.

(defun launcher-exit-code (process-info)
  "The exit code of PROCESS-INFO if it has terminated, else NIL. Never
blocks: UIOP:WAIT-PROCESS returns immediately (and caches) once the
process is gone."
  (when (and process-info
             (not (ignore-errors (uiop:process-alive-p process-info))))
    (ignore-errors (uiop:wait-process process-info))))

(defun launcher-alive-or-clean-p (process-info)
  "Predicate for WAIT-FOR-STATUS-PREFIX's :ALIVE-P. True while the
launcher is running, and true after it exits 0 (a driver that has done
its job); false only once it has exited NON-ZERO, which aborts the wait
immediately instead of burning the rest of the timeout."
  (let ((code (launcher-exit-code process-info)))
    (or (null code) (eql code 0))))

(defun engine-never-started-p (last-status)
  "True when the engine has published no transition at all: LAST-STATUS is
empty or still the BOOTING that INIT-SESSION wrote before the CAD was launched.

This is the discriminator the READY-timeout message was missing. `Timed out,
launcher still running' reads identically for a CAD that is merely slow and for
one sitting on a modal dialog nobody can answer, and telling those apart took
three wrong hypotheses once (cad-runner-wedged-by-modal-dialog). A CAD that has
moved to RUNNING and stopped is a different problem from one that never loaded
run-common.lsp at all."
  (let ((status (string-trim '(#\Space #\Tab #\Newline #\Return)
                             (or last-status ""))))
    (or (zerop (length status))
        (and (>= (length status) 7)
             (string-equal "BOOTING" status :end2 7)))))

(defun ready-timeout-diagnosis (exit-code last-status)
  "The phrase appended to a READY-timeout message, from the launcher's EXIT-CODE
\(NIL while it is alive) and the LAST-STATUS the protocol saw.

Pure, so the wording is testable without launching anything. Three cases, and
the third is the one this exists for:

- the launcher EXITED -- its code is the fact that matters, and
  LAUNCHER-FAILURE-DETAILS already reports a non-zero one with its output;
- it is alive and the engine HAS moved (RUNNING, DONE, ...) -- then it started
  fine and stalled later, which is not a launch problem at all;
- it is alive and the engine NEVER MOVED off BOOTING -- it was started and has
  produced nothing. On Windows that is usually a startup dialog waiting for
  input, and under a hidden main frame (/Automation) the dialog is invisible as
  well as unanswerable: BricsCAD asks which drawing and which profile to use
  when given neither. On macOS the same shape comes from the Accessibility
  prompt that blocks the first `keystroke' from an un-permitted osascript.
  Naming the likely cause here is the whole point -- it is what would have
  pointed at the real one in a single read."
  (cond
    (exit-code (format nil "launcher exited with code ~A" exit-code))
    ((engine-never-started-p last-status)
     "launcher still running but the engine never moved past BOOTING -- it was \
started and has produced nothing; on Windows this is usually a startup dialog \
waiting for input (BricsCAD asks which drawing and which profile when given \
neither, and under a hidden main frame the dialog is invisible as well as \
unanswerable), on macOS an Accessibility prompt blocking osascript")
    (t "launcher still running")))

(defun launcher-state-description (process-info &optional last-status)
  "A short phrase describing the launcher's state, for the READY-timeout
message. A launcher that finished cleanly and a launcher that is STUCK
produce identical protocol symptoms — status.txt frozen at BOOTING,
empty channels — and the one thing that tells them apart is whether the
process is still there. On macOS the stuck case is real and common: the
first `keystroke' from an un-permitted process raises a system
Accessibility prompt, and osascript blocks on that modal until someone
answers it.

LAST-STATUS, when given, sharpens it further — see READY-TIMEOUT-DIAGNOSIS."
  (when process-info
    (ready-timeout-diagnosis (launcher-exit-code process-info) last-status)))

(defun launcher-failure-details (process-info &key (limit 4000) capture)
  "When PROCESS-INFO exited non-zero, return a string with its exit code
and whatever it wrote to stderr/stdout (truncated to LIMIT characters);
NIL while it is alive or when it exited 0.

The text comes from CAPTURE, the CONSOLE-CAPTURE the launch redirected the
process's output into (see MAKE-CONSOLE-CAPTURE), and from the process's own
pipes only when a launcher returned some anyway (PROCESS-CONSOLE-TEXT). It is
read only once the process is known to be dead."
  (let ((code (launcher-exit-code process-info)))
    (when (and code (not (eql code 0)))
      (flet ((tail (which)
               (let ((text (string-right-trim
                            '(#\Newline #\Return)
                            (or (ignore-errors
                                 (process-console-text process-info which
                                                       :capture capture
                                                       :strip-nul nil))
                                ""))))
                 (if (> (length text) limit)
                     (subseq text (- (length text) limit))
                     text))))
        (let ((err (tail :stderr))
              (out (tail :stdout)))
          (format nil "launcher exited with code ~A~@[; stderr: ~A~]~@[; stdout: ~A~]"
                  code
                  (when (plusp (length err)) (string-trim '(#\Newline #\Space) err))
                  (when (plusp (length out)) (string-trim '(#\Newline #\Space) out))))))))

(defun cad-argument-path (path)
  "The text to hand an EXTERNAL CAD process for PATH.

A STRING is passed through UNTOUCHED. It already names a file under the
CAD's rules -- a --dwg argument, $AUTOLISP_BRICSCAD_TEMPLATE -- and this
Lisp has no business reinterpreting it. Calling NAMESTRING on it did
exactly that: NAMESTRING of a string first PARSES it as a pathname of
the Lisp alfe happens to be running on, and the two implementations
disagree. On a Unix host SBCL renders \"C:/t.dwt\" back unchanged; CCL
escapes the colon and produced \"C\\\\:/t.dwt\", which then went to
BricsCAD (alfe-bricscad-template-path-escaped-on-ccl.issue).

A PATHNAME object -- the per-run workdir's run.scr, a bridge script --
belongs to THIS host, so it IS rendered here, but with
UIOP:NATIVE-NAMESTRING: the operating system's spelling, with none of
the Lisp's namestring escapes, because the reader is a separate program
and not this Lisp. On SBCL that is the same string NAMESTRING gives for
an ordinary path."
  (etypecase path
    (string path)
    (pathname (uiop:native-namestring path))))

(defparameter *cad-ready-timeout-batch* 60
  "Default seconds a CAD launched in batch mode has to publish READY.")

(defparameter *cad-ready-timeout-automation* 300
  "Default seconds a CAD started or attached through automation has to publish
READY: CreateObject alone may take DCOM's fixed 120 s, then the bridge waits
for the application, opens the drawing and loads the runtime.")

(defun effective-ready-timeout (cli-options variant &optional default)
  "Seconds the CAD has to publish READY: --ready-timeout ($AUTOLISP_READY_WAIT_SECS)
when given; else the default for VARIANT (:batch or :automation, or DEFAULT
when given) -- or --timeout, if longer: a request may not wait longer than the
start it follows (alfe-cad-lifecycle-rules, timeouts)."
  (let ((explicit (and cli-options (alfe.cli:cli-options-ready-timeout cli-options)))
        (request (and cli-options (alfe.cli:cli-options-timeout cli-options))))
    (or explicit
        (max (or default
                 (if (eq variant :automation)
                     *cad-ready-timeout-automation*
                     *cad-ready-timeout-batch*))
             (or request 0)))))

(defparameter *cad-ready-budget-vbs*
  "' The bridge's own waits fit in alfe's READY timeout, less a margin: the
' bridge gives up first, reports why, and ends a CAD it created -- rather than
' be killed by alfe in the middle of a wait (alfe-cad-lifecycle-rules).
Dim readyDeadline
readyDeadline = DateAdd(\"s\", ${READY_SECS}, Now)
Function BudgetSecs(cap)
  Dim left
  left = DateDiff(\"s\", Now, readyDeadline)
  If left > cap Then left = cap
  If left < 1 Then left = 1
  BudgetSecs = left
End Function
Function BudgetLeft()
  BudgetLeft = (DateDiff(\"s\", Now, readyDeadline) > 0)
End Function
"
  "VBScript included at the top of both COM bridges: READY_SECS is alfe's
READY timeout less 10 s.")

(defparameter *cad-stop-ack-timeout* 15
  "Seconds the CAD has to acknowledge SHUTDOWN (STOPPED) or PREPARE-SHUTDOWN
(RESTORED): it does so between requests, once idle.")

(defparameter *cad-natural-exit-grace* 20
  "Seconds a CAD alfe started has to exit by itself after its QUIT, before it
is terminated -- the same for every CAD, batch and automation alike.")

(defparameter *cad-kill-wait* 10
  "Seconds to wait for a terminated process to be gone.")

(defparameter *cad-close-frame-after* 5
  "Seconds into its natural-exit grace after which a CAD alfe launched that is
still running is asked to close its main window (WM_CLOSE), MS-Windows.
BricsCAD V27 destroys its frame on a QUIT run from its startup script but its
process never ends (alfe-bricscad-v27-quit-timeout); closing the window, as a
user would, ends it with exit code 0. A CAD that exits by itself sooner is
never asked.")

(defun kill-engine-process (info &key (timeout 6) (grace 0) nudge (nudge-after 5))
  "Best-effort terminate the launched engine within TIMEOUT seconds, NEVER
blocking indefinitely. GRACE optionally allows natural exit before termination.
Returns how it ended: :EXITED (by itself, within GRACE, or already gone),
:TERMINATED, :KILLED (it outlived the termination: :urgent), :SURVIVED (still
alive even then), or NIL when INFO is NIL.

`uiop:wait-process' can hang on Windows when the engine (a GUI CAD) is
slow to die, or when a child of it shares the handles — that would freeze
alfe in shutdown and hang the whole job. So this terminates, then POLLS
`process-alive-p' up to TIMEOUT, force-killing (:urgent) if it outlives
that, and never issues an unbounded wait. On exit the OS reaps it.

This lived in the BricsCAD backend, which is where the hazard was first
paid for. It is not BricsCAD-specific — AutoCAD spawns a GUI process the
same way — and having only one backend own the careful version is exactly
how the other one kept the unbounded `wait-process' that this docstring
warns about. Shared here so both use it."
  (unless info
    (return-from kill-engine-process nil))
  (let ((outcome :exited))
    ;; A STOPPED protocol precedes the final QUIT in the CAD script.
    ;; Give that command a bounded opportunity to close naturally. NUDGE,
    ;; a function, is called once if the CAD is still running NUDGE-AFTER
    ;; seconds into the grace (closing its window: *CAD-CLOSE-FRAME-AFTER*);
    ;; the grace goes on, and a CAD that then exits has exited by itself.
    (let ((start (get-internal-real-time))
          (nudged nil))
      (flet ((elapsed ()
               (/ (float (- (get-internal-real-time) start))
                  internal-time-units-per-second)))
        (loop while (and (ignore-errors (uiop:process-alive-p info))
                         (< (elapsed) grace))
              do (when (and nudge (not nudged) (>= (elapsed) nudge-after))
                   (setf nudged t)
                   (ignore-errors (funcall nudge)))
                 (sleep 0.2))))
    (ignore-errors
     (when (uiop:process-alive-p info)
       (when (plusp grace)
         (log-warn "CAD still alive after ~A s of natural shutdown; terminating it" grace))
       (setf outcome :terminated)
       (uiop:terminate-process info)))
    (let ((start (get-internal-real-time)))
      (loop while (and (ignore-errors (uiop:process-alive-p info))
                       (< (/ (float (- (get-internal-real-time) start))
                             internal-time-units-per-second)
                          timeout))
            do (sleep 0.2)))
    (ignore-errors
     (when (uiop:process-alive-p info)
       (setf outcome :killed)
       (uiop:terminate-process info :urgent t)
       ;; :urgent is SIGKILL, which the kernel delivers ASYNCHRONOUSLY: the
       ;; process is doomed but not necessarily REAPED the instant
       ;; terminate-process returns, so process-alive-p can still read true
       ;; for a short window — wider on a loaded machine. A caller that
       ;; checks liveness right after we return (and our own contract —
       ;; "the process is gone when this returns") then sees a survivor
       ;; that is already dying. Poll briefly for the death we just caused,
       ;; still BOUNDED (SIGKILL cannot be trapped, so this resolves in
       ;; milliseconds; the cap only guards a pathological D-state child)
       ;; and never an unbounded wait-process
       ;; (timing-flakes-in-process-and-socket-tests).
       (let ((kstart (get-internal-real-time)))
         (loop while (and (ignore-errors (uiop:process-alive-p info))
                          (< (/ (float (- (get-internal-real-time) kstart))
                                internal-time-units-per-second)
                             2))
               do (sleep 0.02)))))
    (if (ignore-errors (uiop:process-alive-p info)) :survived outcome)))

;;; --- the engine's console: captured to files, never an undrained pipe ---
;;;
;;; alfe used to start the CAD (accoreconsole, bricscad, and the cscript /
;;; osascript launchers) with :OUTPUT :STREAM :ERROR-OUTPUT :STREAM and read
;;; those pipes only once the process had EXITED, for the diagnostics. Nothing
;;; read them while it ran -- the payload travels through the file protocol --
;;; so once the operating system's pipe buffer was full (a few KB to 64 KB)
;;; the engine's next console write blocked for ever. accoreconsole echoes its
;;; whole command line to that console, in UTF-16LE, so a long chatty --mode
;;; batch run hung part-way, at no particular command, until --timeout
;;; (alfe-accoreconsole-console-pipe-not-drained.issue).
;;;
;;; The console now goes to two files in the run's workdir. A file never fills,
;;; so the engine can never block on it; reading it cannot block either, even
;;; when a grandchild (the bricscad.exe a launcher started) still holds the
;;; handle, which reading a pipe to its end-of-file would; it needs no thread,
;;; so it is the same on SBCL and CCL, Windows and POSIX; and --keep leaves the
;;; console in the workdir for a post-mortem. It is the shape the clautolisp
;;; child already had (%RUN-ENGINE-CHILD in backend-clautolisp.lisp).

(defstruct (console-capture (:constructor %make-console-capture))
  "Where a launched engine's standard output and error output go, and the
external format to read them back with."
  (stdout-path nil)
  (stderr-path nil)
  (external-format :iso-8859-1))

(defun make-console-capture (workdir &key (name "engine-console")
                                          (external-format :iso-8859-1))
  "A CONSOLE-CAPTURE into WORKDIR/NAME-stdout.txt and WORKDIR/NAME-stderr.txt.
EXTERNAL-FORMAT is how CONSOLE-CAPTURE-TEXT decodes them (the default is a
total decoder that never signals)."
  (let ((dir (uiop:ensure-directory-pathname workdir)))
    (%make-console-capture
     :stdout-path (merge-pathnames (format nil "~A-stdout.txt" name) dir)
     :stderr-path (merge-pathnames (format nil "~A-stderr.txt" name) dir)
     :external-format (or external-format :iso-8859-1))))

(defun console-capture-launch-keys (capture)
  "The UIOP:LAUNCH-PROGRAM keywords that send the process's standard output
and error output to CAPTURE's files (each truncated first)."
  (list :output (console-capture-stdout-path capture)
        :if-output-exists :supersede
        :error-output (console-capture-stderr-path capture)
        :if-error-output-exists :supersede))

(defun %read-stream-text (stream strip-nul)
  (with-output-to-string (out)
    (loop for ch = (read-char stream nil nil)
          while ch
          unless (and strip-nul (char= ch (code-char 0)))
            do (write-char ch out))))

(defun console-capture-text (capture which &key (strip-nul t))
  "What the engine wrote to WHICH (:STDOUT or :STDERR) of CAPTURE, as a string;
\"\" when there is nothing. Decoded with CAPTURE's external format, falling
back to ISO-8859-1 (which never signals) when that fails. STRIP-NUL removes
the NULs of a UTF-16LE console read byte-wise (accoreconsole). Never blocks:
it reads a file, never a pipe."
  (let ((path (and capture
                   (ecase which
                     (:stdout (console-capture-stdout-path capture))
                     (:stderr (console-capture-stderr-path capture))))))
    (flet ((read-as (format)
             (with-open-file (in path :direction :input
                                      :if-does-not-exist nil
                                      :external-format format)
               (if in (%read-stream-text in strip-nul) ""))))
      (or (and path
               (or (ignore-errors (read-as (console-capture-external-format capture)))
                   (ignore-errors (read-as :iso-8859-1))))
          ""))))

(defun process-console-text (process-info which &key capture (strip-nul t))
  "Everything PROCESS-INFO wrote to WHICH (:STDOUT or :STDERR): the text of
CAPTURE's file, then whatever its pipe still holds when the launcher returned
one (a test launcher may). Call it only once the process is dead -- reading a
live pipe to its end would wait for the process."
  (let ((stream (and process-info
                     (ignore-errors
                      (ecase which
                        (:stdout (uiop:process-info-output process-info))
                        (:stderr (uiop:process-info-error-output process-info)))))))
    (concatenate 'string
                 (console-capture-text capture which :strip-nul strip-nul)
                 (or (and (streamp stream)
                          (open-stream-p stream)
                          (input-stream-p stream)
                          (ignore-errors (%read-stream-text stream strip-nul)))
                     ""))))

;;; --- plug-in support ---------------------------------------------------
;;;
;;; The launcher scripts alfe writes for the CAD (run.scr, the VBScript
;;; bridges) have named slots that plug-ins fill through the hook
;;; :launcher-lines (see the spec chapter "Plug-ins"), and the spawn takes
;;; the working directory and environment a plug-in asks for through the
;;; hook :launch-options. With no active plug-in every function here is the
;;; identity on what it is given.

;;; --- --script-line: lines run at the CAD's top level ----------------
;;;
;;; deferred-error-handler-probe-suite. Each request of alfe's session runs
;;; under the runtime's VL-CATCH-ALL-APPLY, so *ERROR* is never reached
;;; there. The command script's lines AFTER the runtime's LOAD -- which
;;; returns only when the session has ended -- run at the CAD's top level,
;;; as a user's script does. --script-line LINE puts LINE there; the last
;;; line writes script-lines-done.txt, which SHUTDOWN-CAD-SESSION waits for
;;; (script-lines-pending.txt says there is one to wait for) before the
;;; CAD's natural-exit grace starts.

(defparameter *cad-script-lines-timeout* 600
  "Seconds alfe waits, once its session has ended, for the CAD to run the
--script-line lines (script-lines-done.txt). A line that cancels the script
(AutoCAD's *error* after a refused COMMAND input) never lets it appear: the
CAD is then shut down as usual at the end of the wait.")

(defparameter +script-lines-restore-vendor-functions+
  "(progn (if *AUTOLISP_VENDOR_QUIT* (setq quit *AUTOLISP_VENDOR_QUIT*)) (if *AUTOLISP_VENDOR_EXIT* (setq exit *AUTOLISP_VENDOR_EXIT*)) (princ))"
  "The script line put before the --script-line lines: gives QUIT and EXIT
back their vendor definitions, kept by autolisp-bootstrap.lsp before it
redefines them for the session.")

(defun script-lines-scr-text (workdir lines)
  "The command-script text running LINES at the CAD's top level, then
writing WORKDIR/script-lines-done.txt; NIL without LINES. Writes
WORKDIR/script-lines-pending.txt, so the shutdown waits for that marker."
  (when lines
    (let ((done (namestring (merge-pathnames "script-lines-done.txt" workdir))))
      (with-open-file (out (merge-pathnames "script-lines-pending.txt" workdir)
                           :direction :output :if-exists :supersede
                           :if-does-not-exist :create)
        (format out "~D~%" (length lines)))
      (ignore-errors (delete-file (merge-pathnames "script-lines-done.txt" workdir)))
      (with-output-to-string (out)
        ;; The session's bootstrap redefines QUIT and EXIT (to end a
        ;; request, not the CAD); the script lines run after the session,
        ;; at the CAD's own top level, so they get the CAD's own back.
        (write-line +script-lines-restore-vendor-functions+ out)
        (dolist (line lines)
          (write-line line out))
        (format out "(progn (setq alfe--script-lines-done (open ~S \"w\")) (if alfe--script-lines-done (close alfe--script-lines-done)) (princ))~%"
                (substitute #\/ #\\ done))))))

(defun refuse-script-lines-outside-batch (backend cli-options variant)
  "Signal a usage error when --script-line was given for a CAD VARIANT other
than :BATCH: only a command script has a top level after alfe's session."
  (when (and cli-options
             (clautolisp.autolisp-cli:cli-options-script-lines cli-options)
             (not (eq variant :batch)))
    (error 'backend-bootstrap-error
           :backend backend
           :code :script-lines-need-batch
           :message "--script-line runs its lines from the CAD's command script: it needs --mode batch.")))

(defun %wait-for-script-lines (workdir info launched-pid)
  "When WORKDIR/script-lines-pending.txt exists, wait up to
*CAD-SCRIPT-LINES-TIMEOUT* for WORKDIR/script-lines-done.txt -- less if the
CAD process INFO ends first. Returns :DONE, :ENDED, :TIMEOUT, or NIL when
there was nothing to wait for."
  (when (and workdir (present-file (merge-pathnames "script-lines-pending.txt" workdir)))
    (let ((done (merge-pathnames "script-lines-done.txt" workdir))
          (deadline (+ (get-universal-time) *cad-script-lines-timeout*)))
      (loop
        (when (present-file done)
          (return :done))
        (when (and info (not launched-pid)
                   (not (ignore-errors (uiop:process-alive-p info))))
          (return :ended))
        (when (> (get-universal-time) deadline)
          (log-warn "cad-common: the CAD did not finish its --script-line lines within ~D s"
                    *cad-script-lines-timeout*)
          (return :timeout))
        (sleep 0.2)))))

(defun launcher-lines (slot kind variant)
  "The lines the active plug-ins put in SLOT of a launcher script of KIND
(:scr or :vbs) for VARIANT (:batch or :automation)."
  (alfe.plugin:run-hook :launcher-lines slot :kind kind :variant variant))

(defun expand-plugin-slots (template variant)
  "TEMPLATE with each of its three VBScript plug-in slot lines,
${PLUGIN_AFTER_APP}, ${PLUGIN_AFTER_DOCUMENT} and ${PLUGIN_BEFORE_LOAD}, replaced by the lines the
active plug-ins provide for it, or removed with its newline when there are
none — so a run with no plug-in emits the template byte for byte."
  (let ((out template))
    (loop for (placeholder slot) in '(("${PLUGIN_AFTER_APP}"   :after-app)
                                      ("${PLUGIN_AFTER_DOCUMENT}" :after-document)
                                      ("${PLUGIN_BEFORE_CLOSE}" :before-close)
                                      ("${PLUGIN_BEFORE_LOAD}" :before-load))
          do (let ((lines (launcher-lines slot :vbs variant)))
               ;; A string replaces the placeholder; NIL removes it, and with
               ;; it the newline of the line it stood alone on.
               (setf out (uiop:frob-substrings
                          out
                          (list (if lines
                                    placeholder
                                    (format nil "~A~%" placeholder)))
                          (and lines (format nil "~{~A~^~%~}" lines))))))
    out))

(defun %call-with-environment (environment thunk)
  "Call THUNK with the (NAME . VALUE) pairs of ENVIRONMENT set in the
process environment, restoring the previous values afterwards. A NIL VALUE
sets the variable to the empty string (the portable form of \"unset\")."
  (let ((previous (mapcar (lambda (pair) (cons (car pair) (uiop:getenv (car pair))))
                          environment)))
    (unwind-protect
         (progn
           (dolist (pair environment)
             (setf (uiop:getenv (car pair)) (or (cdr pair) "")))
           (funcall thunk))
      (dolist (pair previous)
        (setf (uiop:getenv (car pair)) (or (cdr pair) ""))))))

#+(or win32 windows mswindows)
(progn
  (cffi:define-foreign-library cad-profile-shell32 (t "shell32.dll"))
  (cffi:define-foreign-library cad-profile-ole32 (t "ole32.dll")))

(defun windows-user-profile-directory ()
  "Resolve the current user's profile with SHGetKnownFolderPath, or NIL.
This uses FOLDERID_Profile rather than HOME or an assumed C:/Users path;
SSH/MSYS may omit USERPROFILE and use a different HOME. The Windows-allocated
UTF-16 result is always released, including on conversion failure."
  #+(or win32 windows mswindows)
  (handler-case
      (progn
        (cffi:use-foreign-library cad-profile-shell32)
        (cffi:use-foreign-library cad-profile-ole32)
        (cffi:with-foreign-objects ((guid :uint8 16) (result :pointer))
          ;; FOLDERID_Profile {5E6C858F-0E22-4760-9AFE-EA3317B67173},
          ;; with the first three GUID fields in Windows little-endian order.
          (loop for octet across #(#x8f #x85 #x6c #x5e #x22 #x0e #x60 #x47
                                   #x9a #xfe #xea #x33 #x17 #xb6 #x71 #x73)
                for index from 0
                do (setf (cffi:mem-aref guid :uint8 index) octet))
          (setf (cffi:mem-ref result :pointer) (cffi:null-pointer))
          (unwind-protect
               (when (zerop
                      (cffi:foreign-funcall-pointer
                       (cffi:foreign-symbol-pointer "SHGetKnownFolderPath"
                                                    :library 'cad-profile-shell32)
                       (:convention :stdcall)
                       :pointer guid :uint32 0 :pointer (cffi:null-pointer)
                       :pointer result :int32))
                 (let ((pointer (cffi:mem-ref result :pointer)))
                   (unless (cffi:null-pointer-p pointer)
                     (cffi:foreign-string-to-lisp pointer :encoding :utf-16le))))
            (let ((pointer (cffi:mem-ref result :pointer)))
              (unless (cffi:null-pointer-p pointer)
                (cffi:foreign-funcall-pointer
                 (cffi:foreign-symbol-pointer "CoTaskMemFree"
                                              :library 'cad-profile-ole32)
                 (:convention :stdcall)
                 :pointer pointer :void))))))
    (error (condition)
      (log-debug "Cannot resolve the Windows user profile: ~A" condition)
      nil))
  #-(or win32 windows mswindows)
  nil)

(defun windows-profile-environment (environment current-profile resolver)
  "Return ENVIRONMENT with a missing USERPROFILE resolved for the child.
An explicit launch override, even an unset value, takes precedence. A nonempty
CURRENT-PROFILE needs no repair. Otherwise call RESOLVER once and add its
nonempty result without modifying ENVIRONMENT; fail before spawning if the
actual Windows profile cannot be resolved. No registry setting is changed."
  (cond
    ((or (assoc "USERPROFILE" environment :test #'string-equal)
         (and (stringp current-profile) (plusp (length current-profile))))
     environment)
    (t
     (let ((profile (funcall resolver)))
       (unless (and (stringp profile) (plusp (length profile)))
         (error 'backend-bootstrap-error :backend :cad :code :missing-user-profile
                :message "USERPROFILE is missing and the Windows profile could not be resolved; supply the actual Windows user profile before launching CAD."))
       (log-debug "Restoring missing USERPROFILE for the CAD launcher from the Windows known folder")
       (acons "USERPROFILE" profile environment)))))

(defun call-launcher (launcher argv launch-options &rest keys)
  "Call LAUNCHER as (LAUNCHER ARGV . KEYS), adding :DIRECTORY and applying
the :ENVIRONMENT that LAUNCH-OPTIONS, the result of the :launch-options
hook, carries. The mock launchers of the test suite ignore extra keys.
On native Windows,
a missing USERPROFILE is resolved from the current Windows known folder for
the child launch only; explicit launch environment overrides take precedence."
  (let ((directory (getf launch-options :directory))
        (environment #+(or win32 windows mswindows)
                       (windows-profile-environment
                        (getf launch-options :environment) (uiop:getenv "USERPROFILE")
                        #'windows-user-profile-directory)
                       #-(or win32 windows mswindows)
                       (getf launch-options :environment)))
    (flet ((launch ()
             (apply launcher argv
                    (append (when directory (list :directory directory)) keys))))
      (if environment
          (%call-with-environment environment #'launch)
          (launch)))))

;;; --- detached mode (alfe-detached-mode) --------------------------------
;;;
;;; The :DETACH action of a --detached plan: the runtime leaves its server
;;; loop (DETACH -> "DETACHED N") with the CAD's own I/O back, alfe writes
;;; WORKDIR/detached.txt and starts the --then driver, then waits -- without
;;; heartbeat or request timeouts, nothing runs in the CAD between two
;;; ALFE-SERVE -- for one of:
;;;   RESUMED / READY N   the CAD's ALFE-RESUME: the plan goes on;
;;;   the driver exits    alfe asks the CAD to resume (*DETACHED-RESUME-
;;;                       FUNCTION*, the backend's way to run ALFE-RESUME),
;;;                       then the plan goes on, or the run ends;
;;;   --detached-timeout  the same, the run's status a timeout;
;;;   the CAD dies        the driver is stopped, the run fails.

(defvar *detached-resume-function* nil
  "NIL, or a function of the protocol session that makes the CAD run
ALFE-RESUME (a COM backend's SendCommand). Bound by the backend's EVAL-PLAN.")

;;; The COM bridge's command channel (*owned-com-wait-vbs*): one verb in
;;; WORKDIR/bridge-command.request, the answer in bridge-command.result.

(defun com-bridge-command (workdir verb &key (timeout 20))
  "Ask the run's COM bridge for VERB (\"SHOW\" or \"RESUME\"); return its
answer as (KEY . VALUE) pairs, or NIL when it did not answer within TIMEOUT."
  (let ((request (merge-pathnames "bridge-command.request" workdir))
        (result (merge-pathnames "bridge-command.result" workdir)))
    (when (probe-file result) (ignore-errors (delete-file result)))
    (alfe.protocol.file:write-atomic-file request verb)
    (loop repeat (* 10 timeout)
          when (present-file result)
            do (let ((pairs (loop for line in (uiop:split-string
                                               (alfe.protocol.file:read-file-as-string result)
                                               :separator '(#\Newline #\Return))
                                  for eq = (position #\= line)
                                  when eq collect (cons (subseq line 0 eq)
                                                        (subseq line (1+ eq))))))
                 (ignore-errors (delete-file result))
                 (return pairs))
          do (sleep 0.1))))

(defun com-detached-show (protocol-session)
  "SHOW through the bridge, and WORKDIR/cad-hwnd.txt from its answer."
  (let* ((workdir (alfe.protocol.file:protocol-session-workdir protocol-session))
         (answer (com-bridge-command workdir "SHOW"))
         (hwnd (cdr (assoc "hwnd" answer :test #'string=))))
    (if (null answer)
        (alfe.logging:log-warn "detached: the COM bridge did not answer SHOW")
        (unless (equal "0" (cdr (assoc "error" answer :test #'string=)))
          (alfe.logging:log-warn "detached: the CAD's window could not be maximised (error ~A)"
                                 (cdr (assoc "error" answer :test #'string=)))))
    (when (and hwnd (string/= hwnd "0"))
      (alfe.protocol.file:write-atomic-file (merge-pathnames "cad-hwnd.txt" workdir)
                                            (format nil "~A~%" hwnd)))
    answer))

(defun com-detached-resume (protocol-session)
  "RESUME through the bridge: the CAD runs ALFE-RESUME."
  (com-bridge-command (alfe.protocol.file:protocol-session-workdir protocol-session)
                      "RESUME"))

(defvar *detached-show-function* nil
  "NIL, or a function of the protocol session that shows the CAD's main window
(visible, maximised) once detached and records its handle (cad-hwnd.txt).
Bound by the backend's EVAL-PLAN.")

(defvar *detached-driver-exit-code* nil
  "The --then driver's exit code, once it has exited; NIL otherwise. The run's
exit status combines it with alfe's own (see ALFE.CLI::RUN-PLAN).")

(defvar *detached-driver-process* nil
  "The --then driver still running when the session resumed: it may be inside
SendCommand \"ALFE-RESUME \", which only returns once the resumed session ends.
FINISH-DETACHED-DRIVER waits for it after the close contract.")

(defparameter *detached-driver-finish-seconds* 30
  "Seconds alfe waits, after the close contract, for a driver still running.")

(defun stop-detached-driver (driver)
  "End the --then DRIVER and everything it started. On MS-Windows SBCL starts a
string command through cmd.exe, so the process alfe holds is cmd.exe: ending
only it left the driver (a PowerShell blocked in a COM call, measured) running
as an orphan -- the whole tree goes (taskkill /T /F). Never signals."
  (ignore-errors
   (if (windows-p)
       (let ((pid (uiop:process-info-pid driver)))
         (when pid
           (uiop:run-program (format nil "taskkill /T /F /PID ~D" pid)
                             :ignore-error-status t :output nil :error-output nil)))
       (uiop:terminate-process driver :urgent t)))
  (ignore-errors (uiop:wait-process driver))
  nil)

(defun finish-detached-driver ()
  "After the close contract: wait for a --then driver still running, then stop
it; record its exit code when it exited by itself. Never signals."
  (let ((driver *detached-driver-process*))
    (setf *detached-driver-process* nil)
    (when driver
      (ignore-errors
       (loop repeat (* 10 *detached-driver-finish-seconds*)
             while (uiop:process-alive-p driver)
             do (sleep 0.1))
       (if (uiop:process-alive-p driver)
           (progn
             (alfe.logging:log-warn "detached: the driver is still running after the close; stopping it")
             (stop-detached-driver driver))
           (setf *detached-driver-exit-code* (uiop:wait-process driver)))))
    nil))

(defvar *detached-outcome* nil
  "How the last detached phase ended: :RESUMED, :DRIVER-EXITED (resumed by
alfe), :TIMEOUT, :CAD-DIED or :NOT-RESUMED.")

(defparameter *detached-resume-grace* 60
  "Seconds alfe waits for RESUMED after asking the CAD to resume.")

(defparameter *detached-poll-seconds* 0.25)

(defparameter *detached-driver-exit-grace* 10
  "Seconds alfe still waits for RESUMED once the --then driver has exited,
before resuming the session itself: the driver may have launched ALFE-RESUME
just before exiting.")

(defun detached-handover-pairs (protocol-session)
  "The (KEY . VALUE) pairs of WORKDIR/detached.txt, also given to the --then
driver as ALFE_<KEY> environment variables. A value alfe does not know is
NIL (written empty)."
  (let* ((workdir (alfe.protocol.file:protocol-session-workdir protocol-session))
         (status (alfe.protocol.file:protocol-session-status-path protocol-session))
         (pid-file (find-if #'probe-file
                            (list (merge-pathnames "owned-cad-process.json.pid" workdir)
                                  (merge-pathnames "attached-cad-process.json.pid" workdir)
                                  (merge-pathnames "launched-cad-pid.txt" workdir)
                                  (merge-pathnames "attached-cad-pid.txt" workdir))))
         (hwnd-file (merge-pathnames "cad-hwnd.txt" workdir)))
    (flet ((first-line (path)
             (and path (present-file path)
                  (let ((text (string-trim '(#\Space #\Tab #\Return #\Newline)
                                           (alfe.protocol.file:read-file-as-string path))))
                    (and (plusp (length text))
                         (subseq text 0 (or (position #\Newline text) (length text))))))))
      (list (cons "WORKDIR" (namestring workdir))
            (cons "PROTOCOL_DIR" (namestring (uiop:pathname-directory-pathname status)))
            (cons "STATUS_FILE" (namestring status))
            (cons "ALFE_PID" (princ-to-string (alfe-process-id)))
            (cons "CAD_PID" (first-line pid-file))
            (cons "CAD_HWND" (first-line hwnd-file))))))

(defun alfe-process-id ()
  (alfe.workdir::current-pid))

(defun write-detached-handover (protocol-session)
  "Write WORKDIR/detached.txt, one KEY=VALUE per line. Returns its path."
  (let ((path (merge-pathnames
               "detached.txt"
               (alfe.protocol.file:protocol-session-workdir protocol-session))))
    (alfe.protocol.file:write-atomic-file
     path
     (format nil "~:{~A=~A~%~}"
             (mapcar (lambda (pair) (list (car pair) (or (cdr pair) "")))
                     (detached-handover-pairs protocol-session))))
    path))

(defun start-detached-driver (command protocol-session)
  "Start the --then COMMAND (a shell command line) in the workdir, its
environment carrying the hand-over values as ALFE_<KEY>; its standard
streams are alfe's. Returns the process-info."
  (let ((workdir (alfe.protocol.file:protocol-session-workdir protocol-session)))
    (%call-with-environment
     (mapcar (lambda (pair)
               (cons (if (string= (car pair) "ALFE_PID")
                         "ALFE_PID"
                         (concatenate 'string "ALFE_" (car pair)))
                     (cdr pair)))
             (detached-handover-pairs protocol-session))
     (lambda ()
       (uiop:launch-program command
                            :directory workdir
                            :input :interactive
                            :output :interactive
                            :error-output :interactive)))))

(defun %detached-resumed-status-p (status)
  (and status
       (or (string= status alfe.protocol.file:+status-resumed+)
           (uiop:string-prefix-p alfe.protocol.file:+status-ready-prefix+ status))))

(defun %await-detached-resume (protocol-session seconds alive-p)
  "Wait up to SECONDS for RESUMED / READY N. T when it came."
  (let ((deadline (+ (get-internal-real-time)
                     (* seconds internal-time-units-per-second))))
    (loop
      (when (%detached-resumed-status-p
             (alfe.protocol.file:read-current-status protocol-session))
        (return t))
      (when (or (> (get-internal-real-time) deadline)
                (and alive-p (not (funcall alive-p))))
        (return nil))
      (sleep *detached-poll-seconds*))))

(defun run-detached-phase (protocol-session payload &key alive-p detach-refusal
                                                       (ack-timeout *cad-stop-ack-timeout*))
  "Detach the CAD's session, start the driver, wait for the end of the
detached phase (see the section comment). Returns (VALUES OUTCOME
REQUEST-COUNTER): OUTCOME as *DETACHED-OUTCOME*, REQUEST-COUNTER the N of
the CAD's READY N once resumed (NIL otherwise)."
  (when detach-refusal
    (error 'backend-bootstrap-error
           :backend :cad :phase :detach :code :detached-unsupported
           :message detach-refusal))
  (setf *detached-driver-exit-code* nil
        *detached-outcome* nil)
  (alfe.protocol.file:send-control protocol-session :detach)
  (unless (alfe.protocol.file:wait-for-status-prefix
           protocol-session alfe.protocol.file:+status-detached-prefix+
           :timeout ack-timeout :alive-p alive-p)
    (error 'backend-protocol-error
           :backend :file-protocol :phase :detach :code :detach-not-acknowledged
           :message "The CAD did not acknowledge DETACH."))
  (when *detached-show-function*
    (funcall *detached-show-function* protocol-session))
  (let* ((handover (write-detached-handover protocol-session))
         (then (getf payload :then))
         (timeout (getf payload :timeout))
         (driver (and then (start-detached-driver then protocol-session)))
         (deadline (and timeout (+ (get-internal-real-time)
                                   (* timeout internal-time-units-per-second))))
         (outcome nil))
    (alfe.logging:log-info "detached: the CAD is free for the GUI driver; hand-over in ~A"
                           (namestring handover))
    (alfe.backend:watchdog-phase :detached
                                 (and timeout (+ timeout *detached-resume-grace*)))
    (unwind-protect
         (progn
           (loop
             (let ((status (alfe.protocol.file:read-current-status protocol-session)))
               (cond
                 ((%detached-resumed-status-p status)
                  (setf outcome :resumed)
                  (return))
                 ((and alive-p (not (funcall alive-p)))
                  (setf outcome :cad-died)
                  (return))
                 ((and driver (not (uiop:process-alive-p driver)))
                  (setf *detached-driver-exit-code* (uiop:wait-process driver)
                        driver nil
                        ;; A driver's last act is often to launch
                        ;; ALFE-RESUME and exit: give the CAD a moment.
                        outcome (if (%await-detached-resume
                                     protocol-session *detached-driver-exit-grace*
                                     alive-p)
                                    :resumed
                                    :driver-exited))
                  (return))
                 ((and deadline (> (get-internal-real-time) deadline))
                  (setf outcome :timeout)
                  (return))))
             (sleep *detached-poll-seconds*))
           ;; Driver gone or time out: alfe resumes the session itself.
           (when (member outcome '(:driver-exited :timeout))
             (alfe.logging:log-info "detached: ~A; resuming the session"
                                    (if (eq outcome :timeout)
                                        "--detached-timeout expired"
                                        "the driver exited without ALFE-RESUME"))
             (unless (and *detached-resume-function*
                          (progn (funcall *detached-resume-function* protocol-session)
                                 (%await-detached-resume protocol-session
                                                         *detached-resume-grace*
                                                         alive-p)))
               (setf outcome (if (eq outcome :timeout) :timeout :not-resumed))
               (setf *detached-outcome* outcome)
               (return-from run-detached-phase (values outcome nil)))))
      (when driver
        (cond ((eq outcome :resumed)
               ;; Possibly inside SendCommand "ALFE-RESUME ": finished after the
               ;; close contract (FINISH-DETACHED-DRIVER). One that has just
               ;; ended goes there too, for its exit code.
               (setf *detached-driver-process* driver))
              ((uiop:process-alive-p driver)
               (stop-detached-driver driver)))))
    (setf *detached-outcome* outcome)
    (if (eq outcome :cad-died)
        (values outcome nil)
        ;; RESUMED is followed by READY N at once: the counter goes on from N.
        (progn
          (alfe.protocol.file:wait-for-status-prefix
           protocol-session alfe.protocol.file:+status-ready-prefix+
           :timeout ack-timeout :alive-p alive-p)
          (alfe.backend:watchdog-phase :eval nil)
          (values outcome
                  (parse-trailing-positive-integer
                   (alfe.protocol.file:read-current-status protocol-session)))))))

;;; --- the driver's client of a detached session ----------------------------
;;;
;;; alfe --session WORKDIR --post -x FORM   posts FORM into protocol/stdin.txt
;;;                                         and prints its request number N;
;;; alfe --session WORKDIR --result N [--wait SECS]
;;;                                         prints request N's output once the
;;;                                         CAD's ALFE-SERVE evaluated it.
;;; No CAD and no backend: only the session's protocol files.

(defun %session-protocol-file (session-dir name)
  (merge-pathnames (concatenate 'string "protocol/" name)
                   (uiop:ensure-directory-pathname session-dir)))

(defun %session-status (session-dir)
  (let ((path (%session-protocol-file session-dir "status.txt")))
    (and (present-file path)
         (let ((lines (remove "" (uiop:split-string
                                  (alfe.protocol.file:read-file-as-string path)
                                  :separator '(#\Newline #\Return))
                              :test #'string=)))
           (car (last lines))))))

(defun %status-request-number (status)
  "N in \"DETACHED N\", \"READY N\", \"RUNNING N\", \"DONE N ...\"; NIL otherwise."
  (let ((words (remove "" (uiop:split-string (or status "")) :test #'string=)))
    (and (second words)
         (parse-integer (second words) :junk-allowed t))))

(defun %read-octet-range (path start end)
  (with-open-file (in path :element-type '(unsigned-byte 8) :if-does-not-exist nil)
    (if (null in)
        (make-array 0 :element-type '(unsigned-byte 8))
        (let* ((end (min end (file-length in)))
               (start (min start end))
               (octets (make-array (- end start) :element-type '(unsigned-byte 8))))
          (file-position in start)
          (read-sequence octets in)
          octets))))

(defun %serve-result-line (session-dir request)
  "The (WORD OUT-START OUT-END ERR-START ERR-END) protocol/results.txt
records for REQUEST, or NIL."
  (let ((path (%session-protocol-file session-dir "results.txt")))
    (when (present-file path)
      (dolist (line (uiop:split-string (alfe.protocol.file:read-file-as-string path)
                                       :separator '(#\Newline #\Return)))
        (let ((words (remove "" (uiop:split-string line) :test #'string=)))
          (when (and (= 6 (length words))
                     (eql request (parse-integer (first words) :junk-allowed t)))
            (return (cons (second words)
                          (mapcar (lambda (w) (or (parse-integer w :junk-allowed t) 0))
                                  (cddr words))))))))))

(defun %session-post (session-dir forms)
  (let ((status (%session-status session-dir))
        (stdin (%session-protocol-file session-dir "stdin.txt")))
    (cond
      ((null forms)
       (error 'clautolisp.autolisp-cli:cli-usage-error :option "--post"
              :message "--post needs the forms to post, as -x FORM."))
      ((null status)
       (format *error-output* "~&alfe: no protocol session in ~A~%" session-dir)
       clautolisp.sysexits:+ex-noinput+)
      ((not (uiop:string-prefix-p alfe.protocol.file:+status-detached-prefix+ status))
       (format *error-output* "~&alfe: the session is not detached (status ~A)~%" status)
       clautolisp.sysexits:+ex-tempfail+)
      ((present-file stdin)
       (format *error-output* "~&alfe: a request is already waiting for ALFE-SERVE~%")
       clautolisp.sysexits:+ex-tempfail+)
      (t
       (alfe.protocol.file:write-atomic-file
        stdin (format nil "~{~A~%~}" forms))
       (let ((next (1+ (or (%status-request-number status) 0))))
         (loop for n from next repeat (length forms)
               do (format t "~D~%" n)))
       (finish-output)
       clautolisp.sysexits:+ex-ok+))))

(defun %session-result (session-dir request wait)
  (let ((deadline (+ (get-internal-real-time)
                     (* (or wait 0) internal-time-units-per-second))))
    (loop
      (let ((record (%serve-result-line session-dir request)))
        (when record
          (destructuring-bind (word out-start out-end err-start err-end) record
            (flet ((emit (name start end stream)
                     (write-string
                      (babel:octets-to-string
                       (%read-octet-range (%session-protocol-file session-dir name)
                                          start end)
                       :encoding :utf-8 :errorp nil)
                      stream)
                     (finish-output stream)))
              (emit "stdout.txt" out-start out-end *standard-output*)
              (emit "stderr.txt" err-start err-end *error-output*))
            (return (if (string= word "FAIL")
                        clautolisp.sysexits:+exit-autolisp-error+
                        clautolisp.sysexits:+ex-ok+))))
        (when (> (get-internal-real-time) deadline)
          (format *error-output* "~&alfe: request ~D is not done~@[ after ~D s~]~%"
                  request wait)
          (return clautolisp.sysexits:+ex-tempfail+))
        (sleep 0.2)))))

(defun run-session-client (options)
  "alfe --session WORKDIR --post / --result N: the exit status."
  (let ((session-dir (clautolisp.autolisp-cli:cli-options-session-dir options)))
    (if (clautolisp.autolisp-cli:cli-options-post-p options)
        (%session-post session-dir
                       (loop for action in (clautolisp.autolisp-cli:cli-options-actions options)
                             when (eq (alfe.backend:action-kind action) :eval)
                               collect (alfe.backend:action-payload action)))
        (%session-result session-dir
                         (clautolisp.autolisp-cli:cli-options-result-request options)
                         (clautolisp.autolisp-cli:cli-options-result-wait options)))))

(defun drive-protocol-actions (protocol-session plan
                               &key
                                 (request-timeout 30)
                                 (keep-alive-while-running t)
                                 (process-info nil)
                                 (alive-fn nil)
                                 (shutdown-timeout *cad-stop-ack-timeout*)
                                 (defer-shutdown-p nil)
                                 (detach-refusal nil)
                                 (input-stream  *standard-input*)
                                 (output-stream *standard-output*)
                                 (error-stream  *error-output*)
                                 (staging-product nil))
  "Drive a PLAN of actions through a connected PROTOCOL-SESSION,
waiting for each transition to land. The CAD-side runtime is
expected to walk READY N → RUNNING N → DONE N {OK,FAIL,QUIT} per
the spec's main loop.

Returns an EVAL-RESULT with:
  - status: :success when every action saw `DONE N OK`,
            :failed on any `DONE N FAIL`,
            :aborted on a timeout.
  - output / error-output: the drained stdout.txt / stderr.txt
    captures (the full per-plan transcript — alfe writes them live
    to OUTPUT-STREAM / ERROR-STREAM as each action completes, and
    keeps a copy for the EVAL-RESULT).

Each round-trip waits for a *counter-specific* `DONE N` — generic
`DONE` would match the previous action's stale status the very tick
after send-stdin returns, dropping the new eval's output and any
error message before they could be drained. The counter is seeded
from the runtime's `READY N` (whatever the CAD published when it
became ready) and incremented locally on each send.

INPUT-STREAM/OUTPUT-STREAM/ERROR-STREAM are wired through to the
:interactive REPL loop; the CLI passes the live terminal streams,
tests can pass string streams to drive the REPL in-process.

REQUEST-TIMEOUT bounds how long each round-trip waits for its `DONE N'.
When KEEP-ALIVE-WHILE-RUNNING (the default) and PROCESS-INFO are given,
that budget only guards the READY->RUNNING handshake: once the runtime
publishes `RUNNING N' and the spawned process is alive, the wait is
extended so a legitimately long (eval ...) is not aborted on wall-clock
(alfe-request-timeout-aborts-long-eval). An explicit user `--timeout'
passes KEEP-ALIVE-WHILE-RUNNING NIL to restore a hard cap. PROCESS-INFO
(a UIOP process object) also lets a dead engine abort promptly."
  (let* ((status :success)
         (captured-stdout (make-string-output-stream))
         (captured-stderr (make-string-output-stream))
         ;; Liveness probe over the spawned CAD process, or NIL in tests /
         ;; when the caller has no handle. Consulted by wait-for-status-prefix
         ;; to distinguish "engine still computing" from "engine died".
         ;; ALIVE-FN, when given, replaces it: a CAD whose launcher already
         ;; exited (macOS AppleScript) is watched by its own PID.
         (alive-p (cond (alive-fn alive-fn)
                        (process-info
                         (lambda () (uiop:process-alive-p process-info)))))
         ;; The runtime publishes "READY N" at startup and then walks
         ;; N+1 on each request. We initialise from the currently-
         ;; observed status (typically "READY 0") so the first
         ;; send-action waits for "DONE 1".
         (request-counter (or (parse-trailing-positive-integer
                               (alfe.protocol.file:read-current-status
                                protocol-session))
                              0)))
    (labels
        ((apply-alfe-control (key value)
           "Apply one parsed `[ALFE-CONTROL] KEY=VALUE' sentinel."
           (cond
             ((string-equal key "DEBUG")
              (let ((on (or (string= value "1")
                            (string-equal value "T"))))
                (alfe.logging:set-level (if on :debug :info))))
             ((string-equal key "VERBOSE")
              (let ((on (or (string= value "1")
                            (string-equal value "T"))))
                ;; Don't downgrade from :debug -- VERBOSE=0 means
                ;; "stop verbose chatter", but if debug is also on
                ;; we want to stay at :debug.
                (cond
                  (on
                   (unless (eq alfe.logging:*current-level* :debug)
                     (alfe.logging:set-level :verbose)))
                  (t
                   (when (eq alfe.logging:*current-level* :verbose)
                     (alfe.logging:set-level :info))))))
             (t
              ;; Unknown control key. Log under :debug so the user can
              ;; diagnose typos, but don't fail the drain.
              (alfe.logging:log-debug
               "cad-common: unknown ALFE-CONTROL key ~S (value ~S)"
               key value))))
         (filter-alfe-control-lines (raw)
           "Walk RAW, identify any `[ALFE-CONTROL] KEY=VALUE' lines,
apply them as side effects, and return the chunk with those lines
stripped out. Non-sentinel lines pass through verbatim so the
terminal sees only what the user printed.

The sentinel format is one line per command:
  `[ALFE-CONTROL] KEY=VALUE'
Trailing newlines are preserved on non-sentinel lines so the caller
can write the result straight to OUTPUT-STREAM."
           (let ((accum (make-string-output-stream))
                 (start 0)
                 (sentinel "[ALFE-CONTROL] ")
                 (len (length raw)))
             (loop
               (let ((eol (position #\Newline raw :start start)))
                 (let* ((line-end (or eol len))
                        (line (subseq raw start line-end))
                        (trimmed (string-left-trim '(#\Space #\Tab) line)))
                   (cond
                     ((and (>= (length trimmed) (length sentinel))
                           (string= sentinel trimmed
                                    :end2 (length sentinel)))
                      ;; Sentinel hit -- parse + apply, don't echo.
                      (let* ((rest (subseq trimmed (length sentinel)))
                             (eq-pos (position #\= rest)))
                        (when eq-pos
                          (apply-alfe-control
                           (string-trim '(#\Space #\Tab)
                                        (subseq rest 0 eq-pos))
                           (string-trim '(#\Space #\Tab #\Return)
                                        (subseq rest (1+ eq-pos)))))))
                     (t
                      ;; Non-sentinel: copy through, preserving the
                      ;; newline if there was one.
                      (write-string line accum)
                      (when eol
                        (write-char #\Newline accum))))
                   (if eol
                       (setf start (1+ eol))
                       (return)))))
             (get-output-stream-string accum)))
         (drain-live ()
           "Drain stdout.txt + stderr.txt, append to the capture
streams, and echo to the live OUTPUT-STREAM / ERROR-STREAM so the
user sees CAD output AS each action completes (not deferred to
end-of-plan).

`[ALFE-CONTROL] KEY=VALUE' lines in stdout are intercepted here
(see filter-alfe-control-lines): they apply control side effects
inline -- chiefly toggling alfe.logging:*current-level* -- and are
stripped before the chunk reaches the terminal. Stderr is passed
through verbatim."
           (let ((out (alfe.protocol.file:drain-stdout protocol-session))
                 (err (alfe.protocol.file:drain-stderr protocol-session)))
             (when (plusp (length out))
               (let ((visible (filter-alfe-control-lines out)))
                 ;; Capture the full text (including sentinels) for
                 ;; the eval-result -- tests + diagnostics may want
                 ;; the unfiltered trace. The live stream only sees
                 ;; the filtered text.
                 (write-string out captured-stdout)
                 ;; The dribble records what the USER would have seen, so the
                 ;; FILTERED text: an [ALFE-CONTROL] line is alfe's own
                 ;; signalling, never engine output (alfe-dribble.issue).
                 (when (plusp (length visible))
                   (alfe.dribble:record-output visible)
                   (write-string visible output-stream)
                   (finish-output output-stream))))
             (when (plusp (length err))
               (write-string err captured-stderr)
               (alfe.dribble:record-error-output err)
               (write-string err error-stream)
               (finish-output error-stream))))
         (sync-verbosity-from-runtime ()
           "Re-read protocol/runtime-flags.txt and, if the CAD-side
runtime has toggled *AUTOLISP-DEBUG* / *AUTOLISP-VERBOSE*, mirror
the change into alfe.logging's *current-level* so the alfe-side
trace lines respect the runtime-side switch regardless of what the
--debug / --verbose CLI flag was at startup.

The mapping is `most-specific-wins': DEBUG=1 -> :DEBUG;
VERBOSE=1 -> :VERBOSE; both NIL -> :INFO. We never drop below
:INFO from here -- the CLI's --quiet (which sets :WARN) still
wins because runtime-flags only carries DEBUG/VERBOSE."
           (let ((flags (alfe.protocol.file:read-runtime-flags
                         protocol-session)))
             (when flags
               (let ((desired
                       (cond
                         ((getf flags :debug)   :debug)
                         ((getf flags :verbose) :verbose)
                         (t                     :info))))
                 (unless (eq desired alfe.logging:*current-level*)
                   ;; Only ever transition between debug/verbose/info
                   ;; based on the runtime flags; if the CLI elected
                   ;; :warn (--quiet alone) we leave that alone, the
                   ;; user opted out of debug/verbose chatter at the
                   ;; process level.
                   (unless (eq alfe.logging:*current-level* :warn)
                     (alfe.logging:set-level desired)))))))
         (wait-done ()
           "Wait for the runtime to publish `DONE <request-counter>'.
Sets STATUS based on the OK / FAIL / QUIT suffix. Drains stdout +
stderr right after the match so output reaches alfe before the
next round-trip starts. After draining we also mirror the current
runtime-side verbosity flags into alfe.logging so toggles a REPL
user makes via (setq *autolisp-debug* …) take effect on the next
trace line."
           (incf request-counter)
           (let ((target (format nil "~A ~D"
                                 alfe.protocol.file:+status-done-prefix+
                                 request-counter))
                 ;; RUNNING acknowledgement for this request. Supplied only
                 ;; when the caller opted into keep-alive; an explicit
                 ;; --timeout keeps this NIL so the wait is a hard cap.
                 (running-target
                   (when keep-alive-while-running
                     (format nil "~A ~D"
                             alfe.protocol.file:+status-running-prefix+
                             request-counter))))
             (multiple-value-bind (matched elapsed last)
                 (alfe.protocol.file:wait-for-status-prefix
                  protocol-session target
                  :timeout request-timeout
                  :running-prefix running-target
                  :alive-p alive-p
                  ;; the runtime ended its loop (an INTERRUPT it
                  ;; acknowledged): no DONE will come
                  :fail-prefix '("INTERRUPTED" "STOPPED"))
               (declare (ignore elapsed))
               (drain-live)
               (sync-verbosity-from-runtime)
               (cond
                 ((not matched)
                  (setf status :aborted)
                  nil)
                 ((search " FAIL" last) (setf status :failed))
                 ((search " QUIT" last) nil)
                 (t nil)))))
         (send-action (form-text)
           "Atomically publish FORM-TEXT into stdin.txt, then wait
for the runtime to acknowledge `DONE <next-counter>'."
           ;; The form is this session's INPUT -- the nearest thing a
           ;; file-protocol conversation has to what a user typed -- and it is
           ;; recorded raw and unprefixed, as the format wants
           ;; (alfe-dribble.issue). Before sending, so the transcript reads in
           ;; the order it happened even when the engine answers instantly.
           (alfe.dribble:record-input form-text)
           (alfe.protocol.file:send-stdin protocol-session form-text)
           (wait-done))
         (interactive-loop ()
           "Read balanced forms from INPUT-STREAM, forward each to
the runtime via send-action, drain output, repeat until EOF or the
user types a quit token. Survives runtime errors: a `DONE N FAIL'
shows the error on stderr and the prompt comes back."
           (loop
             (drain-live)
             (write-string *interactive-prompt-primary* output-stream)
             (finish-output output-stream)
             (multiple-value-bind (text eof-p)
                 (alfe.protocol.file:read-balanced-form-from-lines
                  (lambda () (read-line input-stream nil nil))
                  :source-name "<alfe-repl>")
               (cond
                 (eof-p
                  (terpri output-stream)
                  (return))
                 ((or (null text) (zerop (length text)))
                  ;; Blank input — just re-prompt.
                  nil)
                 ((member (string-trim '(#\Space #\Tab #\Newline #\Return)
                                       text)
                          *interactive-quit-tokens* :test #'string-equal)
                  (return))
                 (t
                  ;; In a REPL we want to *see* the value the user just
                  ;; typed -- (+ 1 2) should echo 3 on the next line.
                  ;; The protocol only relays printer output (see the
                  ;; alfe spec's "Action output semantics" section),
                  ;; so wrap each form with (print …) on its way to the
                  ;; runtime. The bootstrap's `print' shadow routes the
                  ;; emitted text through *AUTOLISP_PROTOCOL_STDOUTFILE*,
                  ;; which the next drain-live picks up and writes to
                  ;; OUTPUT-STREAM. -x and -l, which are batch and do
                  ;; NOT auto-print, are unaffected -- they take the
                  ;; :load / :eval branches above and bypass this wrap.
                  (send-action (format nil "(print ~A)" text))
                  ;; A FAILED action in the REPL is recoverable: the
                  ;; runtime stays in the read loop, we surfaced the
                  ;; stderr via drain-live, just reset our local
                  ;; status so the next form gets a clean wait-done.
                  (when (eq status :failed)
                    (setf status :success))))))))
      (log-verbose "cad-common: driving ~D action~:P (request-timeout ~A s)"
                   (length plan) request-timeout)
      (log-debug "cad-common: starting from request-counter ~D"
                 request-counter)
      (dolist (action plan)
        (unless (eq status :success) (return))
        ;; Control-C: INTERRUPT went through the protocol; the plan stops
        ;; here, and the run's shutdown follows (rule 4).
        (when alfe.backend:*interrupt-requested*
          (setf status :aborted)
          (return))
        (log-debug "cad-common: action ~A payload ~S"
                   (alfe.backend:action-kind action)
                   (alfe.backend:action-payload action))
        (case (alfe.backend:action-kind action)
          (:load
           (let* ((payload (alfe.backend:action-payload action))
                  (path (getf payload :path))
                  (load-path (stage-source-as-utf8-bom
                              protocol-session path (getf payload :encoding)
                              staging-product)))
             (send-action (format nil "(load ~S)" load-path))))
          (:eval
           (send-action (alfe.backend:action-payload action)))
          (:main
           (send-action (format nil "(~A)" (alfe.backend:action-payload action))))
          (:interactive
           ;; The CAD-side runtime is already a read-eval loop on
           ;; stdin.txt; alfe just forwards the terminal. We surface
           ;; a one-line banner so the user knows they've crossed
           ;; into the live REPL, then turn the file-IPC loop into
           ;; an interactive one. Exiting the loop falls through to
           ;; the next action in the plan (typically :quit).
           (format output-stream
                   "alfe REPL on CAD backend. Type ~A or end-of-file (Ctrl-D) to exit.~%"
                   (car *interactive-quit-tokens*))
           (finish-output output-stream)
           (interactive-loop))
          (:detach
           ;; --detached (alfe-detached-mode). The --at-resume actions that
           ;; follow run once resumed; a session not resumed ends the plan.
           (multiple-value-bind (outcome counter)
               (run-detached-phase protocol-session
                                   (alfe.backend:action-payload action)
                                   :alive-p alive-p
                                   :detach-refusal detach-refusal)
             (case outcome
               ((:resumed :driver-exited)
                (when counter (setf request-counter counter))
                (drain-live))
               (:timeout (setf status :aborted))
               (t (setf status :failed)))))
          (:quit
           (unless defer-shutdown-p
           (alfe.protocol.file:send-control protocol-session :shutdown)
           (multiple-value-bind (matched elapsed last)
               (alfe.protocol.file:wait-for-status
                protocol-session
                alfe.protocol.file:+status-stopped+
                :timeout shutdown-timeout)
             (declare (ignore elapsed last))
             (drain-live)
             (unless matched
               (setf status :aborted))))))))
    ;; Final drain — catches anything published between the last
    ;; wait-done's drain-live and now (e.g. a buffered newline).
    (let ((out (alfe.protocol.file:drain-stdout protocol-session))
          (err (alfe.protocol.file:drain-stderr protocol-session)))
      (when (plusp (length out))
        (write-string out captured-stdout)
        (write-string out output-stream))
      (when (plusp (length err))
        (write-string err captured-stderr)
        (write-string err error-stream)))
    (finish-output output-stream)
    (finish-output error-stream)
    (make-eval-result
     :status (if alfe.backend:*interrupt-requested* :aborted status)
     ;; interrupted by the user: 130, as a Control-C ends a program
     :exit-code (and alfe.backend:*interrupt-requested* clautolisp.sysexits:+exit-interrupted+)
     :value nil       ; CAD backends don't surface a typed value
     :output (get-output-stream-string captured-stdout)
     :error-output (get-output-stream-string captured-stderr))))

(defun parse-trailing-positive-integer (string)
  "If STRING looks like `<word> <integer> ...' (e.g. \"READY 0\",
\"DONE 7 OK\"), return the integer. NIL when STRING is NIL or has no
integer in the second token slot. Used to seed the request-counter
in drive-protocol-actions from whatever READY N the runtime has
already published when we begin driving."
  (when (and string (plusp (length string)))
    (let* ((parts (uiop:split-string string :separator '(#\Space #\Tab))))
      (when (>= (length parts) 2)
        (ignore-errors (parse-integer (second parts)))))))

;;; --- CAD program discovery + denotation (alfe-backend-selection) ---
;;;
;;; A user may have several CAD versions/locales installed and want to pick
;;; one explicitly. DISCOVER-CAD-PROGRAMS enumerates them ALL (unlike the
;;; per-backend DISCOVER-*-BINARY which return only the best one), each with a
;;; canonical DENOTATION (acad-2026, bricscad-v26, bricscad-v25-fr_FR,
;;; accoreconsole-2022, clautolisp) the CLI can select by. This is the model
;;; behind --list-cad-programs; the selection wiring builds on it.

(defstruct (cad-program (:constructor %make-cad-program) (:copier nil))
  (kind       nil)   ; :acad :accoreconsole :bricscad :clautolisp
  (version    nil)   ; "2026" / "V26" / an alfe version / NIL
  (locale     nil)   ; "fr_FR" (BricsCAD/Windows) or NIL
  (path       nil)   ; executable namestring, or "(embedded)" for clautolisp
  (denotation nil))  ; canonical selector, e.g. "acad-2026"

;; -- version / locale extraction from an install path -----------------

(defun %find-autocad-year (path)
  "The first bare 20NN run in PATH (a namestring), or NIL. Bare = not a
digit on either side, so \"AutoCAD 2026\" yields \"2026\"."
  (loop for i from 0 to (max -1 (- (length path) 4))
        when (and (char= (char path i) #\2) (char= (char path (1+ i)) #\0)
                  (digit-char-p (char path (+ i 2))) (digit-char-p (char path (+ i 3)))
                  (or (zerop i) (not (digit-char-p (char path (1- i)))))
                  (or (>= (+ i 4) (length path)) (not (digit-char-p (char path (+ i 4))))))
          return (subseq path i (+ i 4))))

(defun autocad-release-in-path (path)
  "The AutoCAD product year named by PATH (\"2022\"), or NIL. The
install directory is where the release is written down, and the COM
ProgID resolution reads it from there
(alfe-autocad-cad-selection-ignores-com-progid)."
  (when path
    (%find-autocad-year (namestring path))))

(defun %find-bricscad-version (path)
  "The BricsCAD version token in PATH — \"V\" then digits (e.g. \"V26\"),
upper-cased; \"V26x64\" keeps only \"V26\". NIL when absent."
  (let ((u (string-upcase path)))
    (loop for i from 0 below (length u)
          when (and (char= (char u i) #\V)
                    (< (1+ i) (length u))
                    (digit-char-p (char u (1+ i)))
                    (or (zerop i) (not (alpha-char-p (char u (1- i))))))
            return (let ((j (1+ i)))
                     (loop while (and (< j (length u)) (digit-char-p (char u j))) do (incf j))
                     (concatenate 'string "V" (subseq u (1+ i) j))))))

(defun %find-locale (path)
  "A POSIX-ish locale token in PATH — ll_CC (two lower, '_', two upper, e.g.
\"fr_FR\") — or NIL."
  (loop for i from 0 to (max -1 (- (length path) 5))
        when (and (lower-case-p (char path i)) (lower-case-p (char path (1+ i)))
                  (char= (char path (+ i 2)) #\_)
                  (upper-case-p (char path (+ i 3))) (upper-case-p (char path (+ i 4)))
                  (or (zerop i) (not (alphanumericp (char path (1- i)))))
                  (or (>= (+ i 5) (length path)) (not (alphanumericp (char path (+ i 5))))))
          return (subseq path i (+ i 5))))

(defun %dwg-trueview-path-p (path)
  "True when PATH lies in a DWG TrueView install. The free, read-only DWG
TrueView viewer also ships accoreconsole.exe, but it is not AutoCAD: it
cannot create or modify entities, and its configuration file lives in
Program Files, so for a normal user it aborts on launch (\"configuration
file may be locked\"). It therefore gets its own denotation
(dwgtrueview-YYYY) so that accoreconsole / autocad never select it."
  (search "trueview" (string-downcase (namestring path))))

(defun %cad-denotation (kind version locale &key path)
  "Build the canonical denotation string from KIND + VERSION + LOCALE.
PATH is used to tell DWG TrueView's accoreconsole apart from AutoCAD's."
  (let ((base (ecase kind
                (:acad          (format nil "acad~@[-~A~]" version))
                (:accoreconsole (format nil "~:[accoreconsole~;dwgtrueview~]~@[-~A~]"
                                        (and path (%dwg-trueview-path-p path))
                                        version))
                (:bricscad      (format nil "bricscad~@[-~(~A~)~]" version))
                (:clautolisp    "clautolisp"))))
    (if (and (eq kind :bricscad) locale)
        (format nil "~A-~A" base locale)
        base)))

(defun %cad-program-from-path (kind path)
  "Parse a discovered executable PATH into a CAD-PROGRAM of KIND."
  (let* ((ns (namestring path))
         (version (case kind
                    ((:acad :accoreconsole) (%find-autocad-year ns))
                    (:bricscad              (%find-bricscad-version ns))))
         (locale (when (eq kind :bricscad) (%find-locale ns))))
    (%make-cad-program :kind kind :version version :locale locale :path ns
                       :denotation (%cad-denotation kind version locale :path ns))))

;; -- per-kind, per-OS enumeration -------------------------------------

(defun %glob (pattern) (mapcar #'namestring (directory pattern)))

(defun discover-acad-programs ()
  (cond
    ((windows-p)
     (append (windows-glob-existing-files '("Autodesk/AutoCAD */acad.exe"))
             (%glob "/c/Program Files/Autodesk/AutoCAD */acad.exe")))
    ((macos-p)
     (%glob "/Applications/Autodesk/AutoCAD */AutoCAD *.app/Contents/MacOS/AutoCAD"))))

(defun discover-accoreconsole-programs ()
  (cond
    ((windows-p)
     (append (windows-glob-existing-files '("Autodesk/*/accoreconsole.exe"))
             (%glob "/c/Program Files/Autodesk/*/accoreconsole.exe")))
    ((macos-p)
     (%glob "/Applications/Autodesk/AutoCAD */AutoCAD *.app/Contents/Helpers/AcCoreConsole.app/Contents/MacOS/AcCoreConsole"))))

(defun discover-bricscad-paths ()
  (cond
    ((windows-p)
     (append (windows-glob-existing-files '("Bricsys/*/bricscad.exe"))
             (%glob "/c/Program Files*/Bricsys/*/bricscad.exe")))
    ((macos-p) (%glob "/Applications/BricsCAD*.app/Contents/MacOS/bricscad"))
    ((linux-p) (%glob "/opt/bricsys/bricscad/V*/bricscad"))))

(defun %dedup-programs (programs)
  "Drop programs whose PATH we have already seen (the Windows globs overlap)."
  (let ((seen (make-hash-table :test #'equal)) (out '()))
    (dolist (p programs (nreverse out))
      (unless (gethash (cad-program-path p) seen)
        (setf (gethash (cad-program-path p) seen) t)
        (push p out)))))

(defun clautolisp-program ()
  "clautolisp is embedded in alfe (not forked), so it is always available."
  (%make-cad-program :kind :clautolisp :path "(embedded in alfe)"
                     :denotation "clautolisp"))

(defun discover-cad-programs ()
  "All CAD programs installed on this host, each as a CAD-PROGRAM with a
canonical denotation. clautolisp is always present (embedded)."
  (%dedup-programs
   (append (mapcar (lambda (p) (%cad-program-from-path :acad p))
                   (discover-acad-programs))
           (mapcar (lambda (p) (%cad-program-from-path :accoreconsole p))
                   (discover-accoreconsole-programs))
           (mapcar (lambda (p) (%cad-program-from-path :bricscad p))
                   (discover-bricscad-paths))
           (list (clautolisp-program)))))

(defun print-cad-programs (&optional (stream *standard-output*))
  "The --list-cad-programs output: DENOTATION then PATH, one per line."
  (let ((programs (discover-cad-programs)))
    (if programs
        (dolist (p programs)
          (format stream "~24A ~A~%" (cad-program-denotation p) (cad-program-path p)))
        (format stream "no CAD programs found (clautolisp is always available)~%"))
    (values)))

;;; --- denotation resolution (backend selection, increment 2) --------

(defun %prefix-p (prefix string)
  (and (<= (length prefix) (length string))
       (string= prefix string :end2 (length prefix))))

(defun %denotation-matches-p (query pd)
  "QUERY matches program-denotation PD when it is PD exactly, or a
segment-boundary prefix of it (so \"bricscad\" matches \"bricscad-v26\" and
\"bricscad-v25\" matches \"bricscad-v25-fr_FR\")."
  (or (string= query pd)
      (%prefix-p (concatenate 'string query "-") pd)))

(defun %cad-version-key (program)
  "A sortable integer for 'latest' selection: the AutoCAD year, or the
BricsCAD V-number; 0 when there is no version."
  (let ((v (cad-program-version program)))
    (cond
      ((null v) 0)
      ((and (plusp (length v)) (char-equal (char v 0) #\V))
       (or (parse-integer v :start 1 :junk-allowed t) 0))
      (t (or (parse-integer v :junk-allowed t) 0)))))

;; -- host locale preference (disambiguates same-version installs) -----

(defun %locale-from-lc-value (value)
  "The ll_CC core of a POSIX locale string, or NIL. \"fr_FR.UTF-8\" → \"fr_FR\";
\"C\" / \"POSIX\" / \"en\" → NIL."
  (when (and value (plusp (length value)))
    (let* ((end (or (position #\. value) (position #\@ value) (length value)))
           (base (subseq value 0 end)))
      (when (and (= (length base) 5) (char= (char base 2) #\_)) base))))

(defun %macos-apple-languages ()
  "The macOS AppleLanguages preference as ll_CC codes (\"en-FR\" → \"en_FR\"),
most-preferred first; NIL off macOS or on any failure (best-effort)."
  (when (macos-p)
    (let ((out (ignore-errors
                 (uiop:run-program '("defaults" "read" "-g" "AppleLanguages")
                                   :output :string :ignore-error-status t))))
      (when out
        (let ((result '()) (start 0))
          (loop
            (let ((open (position #\" out :start start)))
              (unless open (return))
              (let ((close (position #\" out :start (1+ open))))
                (unless close (return))
                (let ((tok (substitute #\_ #\- (subseq out (1+ open) close))))
                  (when (and (= (length tok) 5) (char= (char tok 2) #\_))
                    (push tok result)))
                (setf start (1+ close)))))
          (nreverse result))))))

(defun %host-preferred-locales ()
  "Ordered, de-duplicated ll_CC locales the host prefers — macOS
AppleLanguages first, then LC_ALL / LC_CTYPE / LANG — used to pick among
same-version BricsCAD installs of different localisations."
  (let ((acc '()))
    (dolist (loc (append (%macos-apple-languages)
                         (remove nil (mapcar (lambda (v) (%locale-from-lc-value (uiop:getenv v)))
                                             '("LC_ALL" "LC_CTYPE" "LANG")))))
      (pushnew loc acc :test #'string-equal))
    (nreverse acc)))

(defun %locale-rank (program preferred-locales)
  "PROGRAM's position in PREFERRED-LOCALES (earlier = better), or a large
number when it has no locale or none is preferred — so locale-less programs
keep their discovery order."
  (let ((loc (cad-program-locale program)))
    (or (and loc (position loc preferred-locales :test #'string-equal))
        most-positive-fixnum)))

(defun resolve-cad-denotation (denotation programs &key (mode :auto)
                                                        (preferred-locales
                                                         (%host-preferred-locales)))
  "Resolve DENOTATION (a string) against PROGRAMS to a single CAD-PROGRAM, or
NIL when nothing matches. Exact and segment-prefix matches are accepted; among
matches the LATEST version wins, and ties are broken by PREFERRED-LOCALES (the
host's locale preference) so several localised BricsCAD installs of the same
version pick the right one. The virtual =autocad[-VER]= maps to =acad= or
=accoreconsole= per MODE (=:batch= → accoreconsole, else acad), so
=--cad autocad-2022 --mode batch= selects accoreconsole-2022."
  (let* ((q0 (string-downcase (string-trim '(#\Space #\Tab) denotation)))
         (q (if (or (string= q0 "autocad") (%prefix-p "autocad-" q0))
                (concatenate 'string
                             (if (eq mode :batch) "accoreconsole" "acad")
                             (subseq q0 (length "autocad")))
                q0))
         (matches (remove-if-not
                   (lambda (p)
                     (%denotation-matches-p q (string-downcase (cad-program-denotation p))))
                   programs)))
    (when matches
      (let* ((top-version (reduce #'max matches :key #'%cad-version-key :initial-value -1))
             (top (remove-if-not (lambda (p) (= (%cad-version-key p) top-version)) matches)))
        (first (stable-sort (copy-list top) #'<
                            :key (lambda (p) (%locale-rank p preferred-locales))))))))

;;; --- -Efile forwarded to the CAD's own OPEN ------------------------
;;;
;;; encoding-situations-cli-options section 6 point 5. What the CADs' OPEN
;;; does with an encoding was MEASURED (probes/sources/probe-open-encoding.lsp,
;;; writing "A" e-acute "B"):
;;;
;;;   AutoCAD 2022 (LISPSYS 0)  write cp1252; ANY third argument is "too many
;;;                             arguments"; ",ccs=" accepted and ignored.
;;;                             Read decodes cp1252.
;;;   AutoCAD 2022 (LISPSYS 1/2) write cp1252 by default; (open f "w" "utf8")
;;;                             writes UTF-8 without a BOM, "utf8-bom" with
;;;                             one. Read decodes UTF-8, falling back to
;;;                             cp1252 (E1, job 16980926802). An append
;;;                             (open f "a" "utf8") adds UTF-8, and "utf8-bom"
;;;                             on a file that has its BOM adds no second one
;;;                             (sizes 4 -> 6 and 7 -> 9, job 16998925786).
;;;   BricsCAD V25 Windows      write cp1252; third argument accepted, no
;;;                             effect; "w,ccs=UTF-8" writes UTF-8 WITH a BOM,
;;;                             "w,ccs=UTF-16LE" UTF-16LE with a BOM. Read
;;;                             never decodes (raw octets, BOM skipped). An
;;;                             append "a,ccs=" adds no second BOM (UTF-8
;;;                             7 -> 9, UTF-16LE 8 -> 10), while a plain "a"
;;;                             on such a file appends cp1252 (7 -> 8): so
;;;                             ",ccs=" is forwarded on "a" too (job
;;;                             17027935338).
;;;   BricsCAD V26 macOS        writes UTF-8 without a BOM whatever the mode;
;;;                             read returns raw octets.
;;;
;;; So alfe can honour the WRITE direction in two cases: BricsCAD on Windows,
;;; UTF-8 or UTF-16LE, by appending ",ccs=" to the user's "w"/"a" mode; and
;;; AutoCAD, UTF-8, by passing "utf8" as OPEN's third argument to a plain "w"
;;; or "a" -- in the CAD, only when LISPSYS is 1 or 2 (it is read at start-up,
;;; alfe cannot know it beforehand). Both are done by alfe-open* in the
;;; bootstrap, on every action: in code loaded with alfe-load, and in every
;;; protocol request -- the -l file, -x, --main, the REPL -- whose OPEN calls
;;; the emitted autolisp-eval-request-source rewrites in the source text
;;; (alfe-efile-write-not-applied-to-l-file).
;;; Everything else is warned about, never silently dropped -- except a
;;; request for what the CAD does anyway.

(defun %squashed-encoding-name (name)
  "NAME (an encoding spelling) canonicalised through the CLI's alias table,
upcased, with every - and _ removed: utf-8 / UTF8 / utf_8 -> \"UTF8\",
cp1252 / windows-1252 -> \"WINDOWS1252\". A name the table rejects is squashed
as typed."
  (let ((canonical (or (ignore-errors
                        (clautolisp.autolisp-cli:canonical-encoding-name name))
                       name)))
    (remove-if (lambda (ch) (member ch '(#\- #\_)))
               (string-upcase canonical))))

(defun %file-encoding-kind (name)
  "Classify an encoding NAME as :UTF-8, :UTF-16LE, :CP1252, or :OTHER."
  (let ((squashed (%squashed-encoding-name name)))
    (cond ((string= squashed "UTF8") :utf-8)
          ((string= squashed "UTF16LE") :utf-16le)
          ((member squashed '("WINDOWS1252" "CP1252") :test #'string=) :cp1252)
          (t :other))))

(defun cad-file-encoding-plan (backend-name platform write-encoding read-encoding)
  "How the -Efile-write / -Efile-read encodings reach a CAD's own OPEN.
BACKEND-NAME is :BRICSCAD or :AUTOCAD, PLATFORM :WINDOWS / :MACOS (the CAD runs
on alfe's host), WRITE-ENCODING / READ-ENCODING the resolved situation values
(strings, or NIL when none was given).

Returns (values CCS WARNINGS ARG). CCS is the string alfe-open* appends as
\",ccs=CCS\" to a plain \"w\"/\"a\" OPEN mode -- \"UTF-8\" or \"UTF-16LE\",
only for BricsCAD on Windows -- or NIL. ARG is the third argument alfe-open*
passes to a plain \"w\" / \"a\" OPEN -- \"utf8\", only for AutoCAD, and applied
in the CAD only at LISPSYS 1 / 2 -- or NIL. WARNINGS is the list of texts to log: one
per request the CAD cannot honour, with the measured reason. A request for
what the CAD does anyway (cp1252 on Windows, UTF-8 on BricsCAD macOS, a cp1252
read on AutoCAD) is no warning."
  (let ((prefix (format nil "backend ~A: " (symbol-name backend-name)))
        (ccs nil)
        (arg nil)
        (warnings '()))
    (when write-encoding
      (let ((kind (%file-encoding-kind write-encoding)))
        (flet ((refuse (reason)
                 (push (format nil "~A-Efile-write ~A is not forwarded to the CAD's ~
OPEN: ~A." prefix write-encoding reason)
                       warnings)))
          (case backend-name
            (:bricscad
             (case platform
               (:windows
                (case kind
                  (:utf-8 (setf ccs "UTF-8"))
                  (:utf-16le (setf ccs "UTF-16LE"))
                  (:cp1252)
                  (t (refuse "BricsCAD on Windows honours only ,ccs=UTF-8 and ~
,ccs=UTF-16LE (measured, V25); files are written in cp1252"))))
               (:macos
                (unless (eq kind :utf-8)
                  (refuse "BricsCAD on macOS writes UTF-8 whatever the mode (measured, V26)")))
               (t (refuse (format nil "OPEN's encoding is unmeasured on ~(~A~)" platform)))))
            (:autocad
             (case kind
               ;; forwarded as "utf8"; the CAD side checks LISPSYS and warns
               ;; there when it is 0 (alfe-open* in the bootstrap)
               (:utf-8 (setf arg "utf8"))
               (:cp1252)
               (t (refuse "AutoCAD's OPEN takes only \"utf8\" / \"utf8-bom\" (at LISPSYS ~
1/2; none at 0, measured, AutoCAD 2022); files are written in cp1252"))))
            (t (refuse "this backend has no OPEN encoding forwarding"))))))
    (when (and read-encoding
               (not (and (eq backend-name :autocad)
                         (eq (%file-encoding-kind read-encoding) :cp1252))))
      (push (format nil "~A-Efile-read ~A is not forwarded: the CAD's OPEN reads ~
in its own default whatever it is asked (measured: AutoCAD 2022 reads cp1252 at ~
LISPSYS 0, UTF-8 falling back to cp1252 at LISPSYS 1/2; BricsCAD returns octets)."
                    prefix read-encoding)
            warnings))
    (values ccs (nreverse warnings) arg)))

(defvar *cad-file-encoding-warnings-given* '()
  "The CAD-FILE-ENCODING-PLAN warning texts already logged this run.")

(defun cad-open-write-ccs (backend-name cli-options &key (platform (host-os)))
  "Run CAD-FILE-ENCODING-PLAN on CLI-OPTIONS' -Efile-write / -Efile-read
(bare -E included, as the transmitted *AUTOLISP-FILE-*-ENCODING* are), log each
warning once per run, and return (values CCS ARG): the ccs string for
*ALFE-OPEN-WRITE-CCS* and the third argument for *ALFE-OPEN-WRITE-ARG* (each
or NIL)."
  (if (null cli-options)
      (values nil nil)
      (multiple-value-bind (ccs warnings arg)
          (cad-file-encoding-plan
           backend-name platform
           (clautolisp.autolisp-cli:cli-situation-encoding cli-options "file" "write")
           (clautolisp.autolisp-cli:cli-situation-encoding cli-options "file" "read"))
        (dolist (text warnings)
          (unless (member text *cad-file-encoding-warnings-given* :test #'string=)
            (push text *cad-file-encoding-warnings-given*)
            (log-warn "~A" text)))
        (when ccs
          (log-debug "backend ~A: OPEN \"w\"/\"a\" get ,ccs=~A" backend-name ccs))
        (when arg
          (log-debug "backend ~A: OPEN \"w\"/\"a\" get the third argument ~S at LISPSYS 1/2"
                     backend-name arg))
        (values ccs arg))))

;;; --- the CAD's own command-history log (--cad-log, -Elog) ------------
;;;
;;; encoding-situations-cli-options, the `log' situation. In the log and full
;;; bootstrap phases the CAD-side bootstrap points LOGFILEPATH at the workdir's
;;; logs/ directory and sets LOGFILEMODE to 1 (autolisp-log-setup), so the CAD
;;; writes its command-history log there, next to alfe's own debug.log; it is
;;; closed when the engine quits. --cad-log FILE has alfe read it once the
;;; engine is down and copy it, decoded, to FILE.
;;;
;;; How it is decoded, MEASURED:
;;;   AutoCAD 2022              windows-1252 (probe-logfile, MR !428: a PRINCed
;;;                             e-acute reads back 233);
;;;   BricsCAD V25 Windows      windows-1252, no BOM (2026-10-08, job
;;;                             16998925784: the raw log starts 0D 0A 2D, and
;;;                             "Depart" with e-acute is 44 E9 70 61 72 74);
;;;   BricsCAD V26 macOS        writes no log in batch mode (job 16998925783).
;;; So the default is: a BOM names the encoding (UTF-8, UTF-16LE); without one,
;;; windows-1252 on Windows -- both Windows CADs -- and the auto-detect cascade
;;; elsewhere (nothing measured there). An explicit -Elog
;;; overrides it; the bare -E does not reach the log, which the CAD writes in
;;; its own encoding whatever alfe is told.

(defun cad-log-files (workdir)
  "The CAD log files in WORKDIR's logs/ directory, oldest first (by write date,
then name), excluding alfe's own debug.log. NIL when there is none."
  (let* ((dir (merge-pathnames (make-pathname :directory '(:relative "logs"))
                               (uiop:ensure-directory-pathname workdir)))
         (files (remove-if (lambda (p)
                             (string-equal (file-namestring p) "debug.log"))
                           (and (probe-file dir) (uiop:directory-files dir)))))
    (stable-sort (sort (copy-list files) #'string< :key #'file-namestring)
                 #'< :key (lambda (p) (or (ignore-errors (file-write-date p)) 0)))))

(defun %strip-line-terminator-suffix (name)
  "NAME without a trailing line-ending variant (-dos, -unix, -mac, -crlf, -lf,
-cr): the log is decoded first and its line ends normalised afterwards."
  (let ((up (string-upcase name)))
    (dolist (suffix '("-CRLF" "-DOS" "-UNIX" "-MAC" "-LF" "-CR") name)
      (let ((n (length suffix)))
        (when (and (> (length up) n)
                   (string= suffix up :start2 (- (length up) n)))
          (return (subseq name 0 (- (length name) n))))))))

(defun cad-log-decode-encoding (bytes &key explicit (platform (host-os)))
  "The decoder keyword (as ALFE.PROTOCOL.FILE:DECODE-CONSOLE-OCTETS takes it) for
a CAD log whose content is BYTES: the EXPLICIT -Elog encoding when one was given
(a line-ending suffix ignored); else a BOM's (:UTF-8 / :UTF-16LE); else
:CP1252 on Windows and :AUTO elsewhere. A second value, when EXPLICIT names an
encoding the log decoder does not have, is the warning text (the log is then
decoded with :AUTO)."
  (flet ((starts-with (&rest octets)
           (and (>= (length bytes) (length octets))
                (every #'= octets (subseq bytes 0 (length octets))))))
    (cond
      (explicit
       (let ((kw (alfe.protocol.file::%canonical-console-encoding
                  (%strip-line-terminator-suffix explicit))))
         (if (and (eq kw :auto)
                  (not (string-equal (%strip-line-terminator-suffix explicit) "auto")))
             (values :auto
                     (format nil "-Elog ~A: the CAD log is decoded only as UTF-8, ~
UTF-16LE, ISO-8859-1, WINDOWS-1252 or US-ASCII; auto-detected instead." explicit))
             kw)))
      ((starts-with #xEF #xBB #xBF) :utf-8)
      ((starts-with #xFF #xFE) :utf-16le)
      ((eq platform :windows) :cp1252)
      (t :auto))))

(defun %lf-line-ends (text)
  "TEXT with every CR LF (and a lone CR) turned into LF."
  (with-output-to-string (out)
    (let ((n (length text)))
      (loop for i from 0 below n
            for ch = (char text i)
            do (cond ((char= ch #\Return)
                      (write-char #\Newline out)
                      (when (and (< (1+ i) n) (char= (char text (1+ i)) #\Newline))
                        (incf i)))
                     (t (write-char ch out)))))))

(defun decode-cad-log-octets (bytes &key explicit (platform (host-os)))
  "Decode a CAD log's BYTES (see CAD-LOG-DECODE-ENCODING) and normalise its line
ends to LF. A leading UTF-8 or UTF-16LE BOM is not part of the text. Returns
(values TEXT WARNING)."
  (multiple-value-bind (encoding warning)
      (cad-log-decode-encoding bytes :explicit explicit :platform platform)
    (let ((text (alfe.protocol.file:decode-console-octets bytes encoding)))
      (values (%lf-line-ends (string-left-trim (string (code-char #xFEFF)) text))
              warning))))

(defun %file-octet-vector (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let* ((buf (make-array (file-length in) :element-type '(unsigned-byte 8)))
           (got (read-sequence buf in)))
      (if (= got (length buf)) buf (subseq buf 0 got)))))

(defun collect-cad-log (backend-name workdir cli-options &key (platform (host-os)))
  "Read the CAD log files of WORKDIR (CAD-LOG-FILES) and decode each with the
explicit -Elog of CLI-OPTIONS, else the measured default
(CAD-LOG-DECODE-ENCODING). Returns (values ENTRIES STATUS): ENTRIES a list of
(NAME . TEXT); STATUS :COLLECTED, or :NONE when the CAD wrote no log. A file
that cannot be read is warned about and skipped."
  (let ((explicit (and cli-options
                       (clautolisp.autolisp-cli:cli-situation-encoding-explicit
                        cli-options "log")))
        (entries '())
        (warned nil))
    (dolist (path (cad-log-files workdir))
      (handler-case
          (multiple-value-bind (text warning)
              (decode-cad-log-octets (%file-octet-vector path)
                                     :explicit explicit :platform platform)
            (when (and warning (not warned))
              (setf warned t)
              (log-warn "backend ~A: ~A" backend-name warning))
            (push (cons (file-namestring path) text) entries))
        (error (e)
          (log-warn "backend ~A: the CAD log ~A cannot be read: ~A"
                    backend-name (file-namestring path) e))))
    (values (nreverse entries) (if entries :collected :none))))


;;; Owned COM lifecycle: keep the startup bridge and its exact APP reference.
;;;
;;; Contract 2 (alfe-owned-cad-termination-after-recorded-results, pjb
;;; 2026-11-06). Once the run's results are recorded and the live CAD has
;;; acknowledged RESTORED, alfe writes the FRONTIER, owned-close-frontier.txt.
;;; Past it, what the CAD does while it goes away is a diagnostic, not the
;;; run's result. The retained startup bridge closes the documents without
;;; saving, calls Quit on its exact object and says so (close-owned.result).
;;; alfe then has the helper wait a bounded time for THAT process --
;;; revalidated by PID, creation ticks, image name, session and owner SID --
;;; and terminate it if it outlives the grace. The process must be gone: a
;;; survivor, or an identity alfe cannot confirm, fails the run. Its exit code
;;; (0, 0xBABE, 0xC0000005...) and whether it was forced go to the cleanup
;;; report. A Quit that blocks (a dialog) cannot block alfe: past QUIT-TIMEOUT
;;; the bridge is stopped and the helper runs with no grace.
;;;
;;; Every file of the handshake is written to a .tmp and renamed, and read only
;;; once complete -- its last line end=1 -- so a half-written file is never
;;; taken for an answer (alfe-owned-com-close-reads-partial-result).

(defparameter *owned-cad-close-contract* 2
  "Version of the owned-CAD close contract the handshake files carry.")

(defun %elapsed-seconds (start)
  (/ (float (- (get-internal-real-time) start)) internal-time-units-per-second))

(defun %utc-timestamp (&optional (time (get-universal-time)))
  (multiple-value-bind (s mi h d mo y) (decode-universal-time time 0)
    (format nil "~4,'0D-~2,'0D-~2,'0DT~2,'0D:~2,'0D:~2,'0DZ" y mo d h mi s)))

(defparameter *owned-cad-process-script*
  "param([ValidateSet('Capture','Finish','Windows','Descendants')][string]$Operation,[string]$IdentityFile,[Int64]$WindowHandle=0,[int]$ProcessId=0,[string]$Invocation='',[string]$ReportFile='',[int]$GraceSeconds=20,[int]$KillSeconds=10,[string]$Evidence='window',[string]$ExpectStart='',[string]$NotBeforeTicks='0')
$ErrorActionPreference='Stop'
function Write-Atomic([string]$Path,[string[]]$Lines) {
 $tmp=$Path+'.tmp'
 Set-Content -LiteralPath $tmp -Value $Lines -Encoding ASCII
 Move-Item -LiteralPath $tmp -Destination $Path -Force
}
function Get-OwnerSid([int]$Id) {
 try {
  $w=Get-CimInstance Win32_Process -Filter ('ProcessId='+$Id)
  if(!$w){return ''}
  $o=Invoke-CimMethod -InputObject $w -MethodName GetOwnerSid
  if($o.ReturnValue -ne 0){return ''}
  return [string]$o.Sid
 } catch { return '' }
}
if($Operation -eq 'Windows') {
 # Diagnostics for a CAD that never becomes quiescent: the top-level windows of
 # the process and of its children (a modal dialog, a crash reporter), one per
 # line -- pid, class, visible, enabled, title -- into ReportFile (UTF-8).
 Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class BusyCadWindows {
 public delegate bool EnumProc(IntPtr h,IntPtr l);
 [DllImport(\"user32.dll\")] public static extern bool EnumWindows(EnumProc f,IntPtr l);
 [DllImport(\"user32.dll\")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 [DllImport(\"user32.dll\",CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h,StringBuilder s,int n);
 [DllImport(\"user32.dll\",CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h,StringBuilder s,int n);
 [DllImport(\"user32.dll\")] public static extern bool IsWindowVisible(IntPtr h);
 [DllImport(\"user32.dll\")] public static extern bool IsWindowEnabled(IntPtr h);
 [DllImport(\"user32.dll\")] public static extern bool EnumChildWindows(IntPtr p,EnumProc f,IntPtr l);
 // A dialog's message and buttons (Static, Button children): what it asks.
 public static string Texts(IntPtr d) {
  var r=new List<string>();
  EnumChildWindows(d,delegate(IntPtr h,IntPtr l){
   var c=new StringBuilder(256); GetClassName(h,c,256);
   var k=c.ToString();
   if((k==\"Static\"||k==\"Button\") && IsWindowVisible(h)){
    var t=new StringBuilder(2048); GetWindowText(h,t,2048);
    var x=t.ToString().Replace(\"\\r\",\" \").Replace(\"\\n\",\" \").Trim();
    if(x.Length>0){r.Add(k+\"=\"+x);}
   }
   return true;},IntPtr.Zero);
  return String.Join(\" | \",r.ToArray());
 }
 public static List<string> List(HashSet<uint> pids) {
  var r=new List<string>();
  EnumWindows(delegate(IntPtr h,IntPtr l){
   uint pid; GetWindowThreadProcessId(h,out pid);
   if(pids.Contains(pid) && IsWindowVisible(h)){
    var t=new StringBuilder(512); GetWindowText(h,t,512);
    var c=new StringBuilder(256); GetClassName(h,c,256);
    r.Add(pid+\" \"+c+\" enabled=\"+(IsWindowEnabled(h)?1:0)+\" \"+t);
    if(c.ToString()==\"#32770\"){r.Add(\"  \"+Texts(h));}
   }
   return true;},IntPtr.Zero);
  return r;
 }
}
'@
 $ids=New-Object 'System.Collections.Generic.HashSet[uint32]'
 [void]$ids.Add([uint32]$ProcessId)
 try { Get-CimInstance Win32_Process -Filter ('ParentProcessId='+$ProcessId) | ForEach-Object { [void]$ids.Add([uint32]$_.ProcessId) } } catch {}
 $lines=@([BusyCadWindows]::List($ids))
 if($lines.Count -eq 0){$lines=@('no visible top-level window for pid '+$ProcessId)}
 Set-Content -LiteralPath $ReportFile -Value $lines -Encoding UTF8
 exit 0
}
# The processes the CAD left behind (alfe-cad-crash-dialogs-and-dedicated-
# runner-cleanup): its descendants -- created after their parent, in its
# session, by the same account -- and the WerFault.exe -p <its pid> that WER
# started for its crash. A crash reporter (senddmp.exe, bricscad_crash_reporter
# .exe) or its dialog must not outlive the run. Ended through a handle whose
# creation time is checked again; reported as pid:name:outcome.
function End-OwnedDescendants([int]$root,[int64]$rootTicks,[string]$sid,[int]$session){
 $out=@()
 try{$all=@(Get-CimInstance Win32_Process -ErrorAction Stop)}catch{return @('query:'+$_.Exception.Message)}
 $owned=@{}; $owned[$root]=$rootTicks
 $found=New-Object System.Collections.ArrayList
 $changed=$true
 while($changed){
  $changed=$false
  foreach($q in $all){
   $qid=[int]$q.ProcessId
   if($owned.ContainsKey($qid) -or $null -eq $q.CreationDate){continue}
   $created=$q.CreationDate.ToUniversalTime().Ticks
   $parent=[int]$q.ParentProcessId
   $child=$owned.ContainsKey($parent) -and $created -ge $owned[$parent]
   $wer=($q.Name -match '(?i)^werfault\\.exe$') -and ([string]$q.CommandLine -match ('(?i)\\s-p\\s+'+$root+'(\\s|$)')) -and $created -ge $rootTicks
   if(($child -or $wer) -and [int]$q.SessionId -eq $session){$owned[$qid]=$created; [void]$found.Add($q); $changed=$true}
  }
 }
 foreach($q in $found){
  $tag=('{0}:{1}' -f $q.ProcessId,$q.Name)
  $qs=Get-OwnerSid ([int]$q.ProcessId)
  if($sid -and $qs -and $qs -ne $sid){$out+=($tag+':foreign-owner'); continue}
  $pp=$null; try{$pp=Get-Process -Id ([int]$q.ProcessId) -ErrorAction Stop}catch{}
  if(!$pp){$out+=($tag+':gone'); continue}
  try{$same=[Math]::Abs($pp.StartTime.ToUniversalTime().Ticks - $q.CreationDate.ToUniversalTime().Ticks) -lt 10000000}catch{$same=$false}
  if(!$same){$out+=($tag+':pid-reused'); continue}
  try{$pp.Kill(); if($pp.WaitForExit(5000)){$out+=($tag+':ended')}else{$out+=($tag+':survived')}}catch{$out+=($tag+':kill-failed')}
 }
 return $out
}
if($Operation -eq 'Descendants') {
 $me=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $session=(Get-Process -Id $PID).SessionId
 $list=@(End-OwnedDescendants $ProcessId ([int64]$NotBeforeTicks) $me $session)
 $ended=@($list | Where-Object {$_ -match ':ended$'}).Count
 Write-Atomic $ReportFile @(('pid='+$ProcessId),('found='+$list.Count),('ended='+$ended),('processes='+($list -join ' ')),'end=1')
 exit 0
}
if($Operation -eq 'Capture') {
 [uint32]$cadId=$ProcessId
 if(!$cadId) {
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class OwnedCadWindow {
 [DllImport(\"user32.dll\")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd,out uint pid);
}
'@
  [void][OwnedCadWindow]::GetWindowThreadProcessId([IntPtr]$WindowHandle,[ref]$cadId)
 }
 if(!$cadId){throw 'Cannot identify the COM application window process.'}
 # A receipt's process may have exited by itself (AutoCAD 2022 does when
 # its CreateObject failed, 429): exit 3, nothing to capture or end.
 if($ExpectStart -and !(Get-Process -Id $cadId -ErrorAction SilentlyContinue)){[Console]::Out.WriteLine('gone: pid {0} has already exited' -f $cadId); exit 3}
 $cad=Get-Process -Id $cadId -ErrorAction Stop
 # A receipt taken before the CAD could answer (CREATEDSTART=, WMI time):
 # the PID must still name the process created then, to the second.
 if($ExpectStart) {
  $want=[Management.ManagementDateTimeConverter]::ToDateTime($ExpectStart).ToUniversalTime()
  $have=$cad.StartTime.ToUniversalTime()
  if([Math]::Abs(($have-$want).TotalSeconds) -ge 1){throw ('pid {0} started at {1:o}, the receipt says {2:o}' -f $cadId,$have,$want)}
 }
 $identity=[ordered]@{pid=[int]$cadId;startTicks=$cad.StartTime.ToUniversalTime().Ticks.ToString();name=$cad.ProcessName;session=[int]$cad.SessionId;sid=(Get-OwnerSid ([int]$cadId));invocation=$Invocation;evidence=$Evidence;capturedUtc=[DateTime]::UtcNow.ToString('o')}
 Write-Atomic $IdentityFile @(($identity | ConvertTo-Json))
 Write-Atomic ($IdentityFile + '.pid') @([string]$cadId)
 exit 0
}
# Finish: the process captured above must be gone. Wait for it, terminate it
# past the grace -- through the handle whose identity was just revalidated,
# never by name -- and report what happened. Exit 0 only when it is gone.
$r=[ordered]@{contract='2';pid='';'start-ticks'='';name='';session='';sid='';invocation='';'grace-seconds'=[string]$GraceSeconds;'kill-seconds'=[string]$KillSeconds;outcome='';forced='0';disappeared='0';'exit-code'='';'exit-code-hex'='';'waited-ms'='0';'kill-waited-ms'='0';detail='';'finished-utc'=''}
try {
 $id=Get-Content -LiteralPath $IdentityFile -Raw | ConvertFrom-Json
 $r.pid=[string]$id.pid; $r.'start-ticks'=[string]$id.startTicks; $r.name=[string]$id.name
 $r.session=[string]$id.session; $r.sid=[string]$id.sid; $r.invocation=[string]$id.invocation
 $p=$null
 try { $p=Get-Process -Id ([int]$id.pid) -ErrorAction Stop; $null=$p.Handle } catch { $p=$null }
 if(!$p) { $r.outcome='already-gone'; $r.disappeared='1' }
 else {
  $start=$null
  try { $start=$p.StartTime.ToUniversalTime().Ticks } catch { $start=$null }
  if($null -eq $start) {
   if($p.HasExited) { $r.outcome='already-gone'; $r.disappeared='1'; $r.detail='exited before its creation time could be read' }
   else { $r.outcome='identity-uncertain'; $r.detail='creation time unreadable; left untouched' }
  }
  elseif($start -ne [int64]$id.startTicks) { $r.outcome='pid-reused'; $r.disappeared='1'; $r.detail='the PID names another process now; left untouched' }
  else {
   $sid=Get-OwnerSid $p.Id
   if(!$p.HasExited -and ($p.ProcessName -ne $id.name -or [int]$p.SessionId -ne [int]$id.session -or ($id.sid -and $sid -ne $id.sid))) {
    $r.outcome='identity-mismatch'
    $r.detail=('name {0} session {1} sid {2}; left untouched' -f $p.ProcessName,$p.SessionId,$sid)
   }
   else {
    $sw=[Diagnostics.Stopwatch]::StartNew()
    $done=$p.WaitForExit([Math]::Max(0,$GraceSeconds)*1000)
    $r.'waited-ms'=[string]$sw.ElapsedMilliseconds
    if($done) { $r.outcome='exited' }
    else {
     $r.forced='1'
     try { $p.Kill() } catch { $r.detail='Kill: '+$_.Exception.Message }
     $sw=[Diagnostics.Stopwatch]::StartNew()
     $gone=$p.WaitForExit([Math]::Max(1,$KillSeconds)*1000)
     $r.'kill-waited-ms'=[string]$sw.ElapsedMilliseconds
     if($gone) { $r.outcome='forced' } else { $r.outcome='survived' }
    }
    if($p.HasExited) {
     $u=[BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$p.ExitCode),0)
     $r.'exit-code'=[string]$u; $r.'exit-code-hex'=('0x{0:X8}' -f $u); $r.disappeared='1'
    }
   }
  }
 }
} catch { $r.outcome='error'; $r.detail=$_.Exception.Message }
$r.'finished-utc'=[DateTime]::UtcNow.ToString('o')
$lines=@(); foreach($k in $r.Keys){ $lines+=($k+'='+(([string]$r[$k]) -replace '[\\r\\n]',' ')) }
$lines+='end=1'
Write-Atomic $ReportFile $lines
if($r.disappeared -eq '1'){exit 0}
exit 1
")
(defparameter *owned-com-watch-vbs*
  "' Watchdog (alfe-cad-lifecycle-rules): the bridge outlives neither alfe nor
' the CAD. lifeAlfePid and lifeCadPid are set by the capture; left Empty (a
' test fixture), the watch is off.
Dim lifeAlfePid, lifeCadPid, lifeTick, lifeSolePid
lifeTick = 0
' The window handle of APP, read with bounded retries: a CAD still starting
' rejects calls (RPC_E_CALL_REJECTED), and an unguarded read ended the bridge
' with no identity captured. 0 when it never answered.
Function OwnedWindowHandle(a)
  Dim attempt, h
  OwnedWindowHandle = 0
  For attempt = 1 To 40
    On Error Resume Next
    Err.Clear
    h = a.HWND
    If Err.Number = 0 Then
      On Error GoTo 0
      OwnedWindowHandle = h
      Exit Function
    End If
    Err.Clear
    On Error GoTo 0
    WScript.Sleep 250
  Next
End Function
' Capture the created CAD by PID, when its window cannot be read. Only for
' lifeSolePid: the ONE acad.exe /Automation that appeared across this run's
' CreateObject (set by the AutoCAD bridge; several appearing is ambiguous and
' leaves it 0). Returns the helper's exit code, or -1 when there is no such
' PID (autocad-com-bootstrap-timeout-leaves-detached-engine).
Function CaptureOwnedByPid(pid, evidence)
  Dim sh, root
  CaptureOwnedByPid = -1
  If CLng(\"0\" & pid) <= 0 Then Exit Function
  root = fso.GetParentFolderName(runFile)
  Set sh = CreateObject(\"WScript.Shell\")
  CaptureOwnedByPid = sh.Run(\"powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \" & Chr(34) & fso.BuildPath(root, \"owned-cad-process.ps1\") & Chr(34) & \" -Operation Capture -IdentityFile \" & Chr(34) & fso.BuildPath(root, \"owned-cad-process.json\") & Chr(34) & \" -Invocation \" & Chr(34) & root & Chr(34) & \" -ProcessId \" & CStr(pid) & \" -Evidence \" & evidence, 0, True)
End Function
Function ProcessAlive(pid)
  Dim procs
  ProcessAlive = True
  On Error Resume Next
  Set procs = GetObject(\"winmgmts:\\\\.\\root\\cimv2\").ExecQuery(\"SELECT ProcessId FROM Win32_Process WHERE ProcessId = \" & CStr(pid))
  If Err.Number = 0 Then ProcessAlive = (procs.Count > 0)
  Err.Clear
  On Error GoTo 0
End Function
Function ReadPid(path)
  Dim stream
  ReadPid = 0
  On Error Resume Next
  If fso.FileExists(path) Then
    Set stream = fso.OpenTextFile(path, 1)
    ReadPid = CLng(Trim(stream.ReadAll))
    stream.Close
  End If
  Err.Clear
  On Error GoTo 0
End Function
")
(defparameter *owned-com-snapshot-vbs*
  "Dim lifeSnapshot, lifeClosed, lifeIndex
' The documents open before the run: an ATTACHED CAD keeps them; only what
' the run opened is closed, without saving (alfe-cad-lifecycle-rules).
Function DocumentKey(d)
  On Error Resume Next
  DocumentKey = LCase(d.FullName)
  If Err.Number <> 0 Or DocumentKey = \"\" Then
    Err.Clear
    DocumentKey = LCase(d.Name)
  End If
  On Error GoTo 0
End Function
Function CloseRunDocuments()
  ' Close, WITHOUT saving, every document not in the snapshot; return the
  ' count closed, or -1 when a Close failed (the caller retries).
  Dim i, d
  CloseRunDocuments = 0
  On Error Resume Next
  For i = app.Documents.Count - 1 To 0 Step -1
    Err.Clear
    Set d = app.Documents.Item(i)
    If Err.Number = 0 Then
      If InStr(lifeSnapshot, \"|\" & DocumentKey(d) & \"|\") = 0 Then
        d.Close False
        If Err.Number <> 0 Then
          AppendLine errFile, \"ATTACHED-CLOSE error=\" & Err.Number & \" description=\" & Err.Description
          CloseRunDocuments = -1
          Exit For
        End If
        CloseRunDocuments = CloseRunDocuments + 1
      End If
    End If
  Next
  Set d = Nothing
  Err.Clear
  On Error GoTo 0
End Function
lifeSnapshot = \"|\"
On Error Resume Next
For lifeIndex = 0 To app.Documents.Count - 1
  lifeSnapshot = lifeSnapshot & DocumentKey(app.Documents.Item(lifeIndex)) & \"|\"
Next
Err.Clear
On Error GoTo 0
")
(defparameter *owned-com-capture-vbs*
  "' Keep this exact COM reference; never rediscover an arbitrary ROT instance.
Dim lifeShell, lifeRoot, lifeHelper, lifeIdentity, lifeRequest, lifeResult, lifeCode, lifeDoc, lifeStream, lifeAttempt, lifeError, lifeDescription, lifeHandle
Set lifeShell = CreateObject(\"WScript.Shell\")
lifeRoot = fso.GetParentFolderName(runFile)
lifeHelper = fso.BuildPath(lifeRoot, \"owned-cad-process.ps1\")
lifeIdentity = fso.BuildPath(lifeRoot, \"owned-cad-process.json\")
lifeRequest = fso.BuildPath(lifeRoot, \"close-owned.request\")
lifeResult = fso.BuildPath(lifeRoot, \"close-owned.result\")
' alfe --detached (alfe-detached-mode): one verb per bridge-command.request,
' answered in bridge-command.result -- SHOW (the main window visible and
' maximised, its handle) and RESUME (the CAD runs ALFE-RESUME).
Dim lifeCmdRequest, lifeCmdResult, lifeVerb, lifeCmdError, lifeCmdDoc
lifeCmdRequest = fso.BuildPath(lifeRoot, \"bridge-command.request\")
lifeCmdResult = fso.BuildPath(lifeRoot, \"bridge-command.result\")
lifeAlfePid = CLng(\"0${ALFE_PID}\")
' Captured as soon as the CAD answers, BEFORE the waits that can outlast the
' READY timeout (AutoCAD's WaitQuiescent): a start that fails there must still
' leave the identity alfe's failed-start path ends the CAD by
' (autocad-com-bootstrap-timeout-leaves-detached-engine).
lifeHandle = OwnedWindowHandle(app)
If created Then
  lifeCode = 1
  If lifeHandle <> 0 Then lifeCode = lifeShell.Run(\"powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \" & Chr(34) & lifeHelper & Chr(34) & \" -Operation Capture -IdentityFile \" & Chr(34) & lifeIdentity & Chr(34) & \" -Invocation \" & Chr(34) & lifeRoot & Chr(34) & \" -WindowHandle \" & CStr(lifeHandle) & \" -Evidence window\", 0, True)
  If lifeCode <> 0 Then lifeCode = CaptureOwnedByPid(lifeSolePid, \"sole-new-process\")
  If lifeCode <> 0 Then
    AppendLine errFile, \"ERROR COM bridge: the identity of the CAD this run created could not be captured (window handle \" & lifeHandle & \", sole new process \" & CLng(\"0\" & lifeSolePid) & \")\"
    WScript.Quit 5
  End If
  lifeCadPid = ReadPid(lifeIdentity & \".pid\")
Else
  ' An attached CAD is watched, never ended: its identity goes elsewhere.
  If lifeHandle <> 0 Then
    lifeCode = lifeShell.Run(\"powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \" & Chr(34) & lifeHelper & Chr(34) & \" -Operation Capture -IdentityFile \" & Chr(34) & fso.BuildPath(lifeRoot, \"attached-cad-process.json\") & Chr(34) & \" -Invocation \" & Chr(34) & lifeRoot & Chr(34) & \" -WindowHandle \" & CStr(lifeHandle), 0, True)
    If lifeCode = 0 Then lifeCadPid = ReadPid(fso.BuildPath(lifeRoot, \"attached-cad-process.json.pid\"))
  End If
End If
' The load below enters the file protocol loop; retain APP while it runs.
")
(defparameter *owned-com-wait-vbs*
  "VBSDebug \"wait loop: retaining the CAD\"
Do
  If fso.FileExists(lifeRequest) Then
    VBSDebug \"wait loop: close requested\"
    lifeCode = 0
${PLUGIN_BEFORE_CLOSE}
    If created Then
      ' The native command can still be unwinding after RESTORED.
      ' Bound retries on this exact application; never rediscover or kill one.
      For lifeAttempt = 1 To 40
        On Error Resume Next
        Err.Clear
        For lifeIndex = app.Documents.Count - 1 To 0 Step -1
          Set lifeDoc = app.Documents.Item(lifeIndex)
          lifeDoc.Close False
          If Err.Number <> 0 Then Exit For
        Next
        If Err.Number = 0 Then Call app.Quit
        lifeError = Err.Number
        lifeDescription = Err.Description
        Err.Clear
        On Error GoTo 0
        If lifeError = 0 Then Exit For
        AppendLine errFile, \"OWNED-COM-CLOSE attempt=\" & lifeAttempt & \" error=\" & lifeError & \" description=\" & lifeDescription
        WScript.Sleep 250
      Next
      lifeCode = lifeError
      ' Quit may need the last automation references released before exit.
      Set lifeDoc = Nothing
      Set doc = Nothing
      Set app = Nothing
      ' A disconnected COM call can mean Quit succeeded. alfe, not this
      ' bridge, then proves the created process gone (or ends it).
    Else
      ' ATTACHED: close what the run opened, put the window back as it was,
      ' and disconnect. Never Quit a CAD alfe did not start.
      For lifeAttempt = 1 To 40
        lifeClosed = CloseRunDocuments()
        If lifeClosed >= 0 Then Exit For
        WScript.Sleep 250
      Next
      If lifeClosed < 0 Then lifeCode = 1
      On Error Resume Next
      If Not IsEmpty(lifeWasVisible) Then app.Visible = lifeWasVisible
      Err.Clear
      On Error GoTo 0
      Set lifeDoc = Nothing
      Set doc = Nothing
      Set app = Nothing
    End If
    Set lifeStream = fso.CreateTextFile(lifeResult & \".tmp\", True)
    lifeStream.WriteLine \"contract=2\"
    If created Then
      lifeStream.WriteLine \"owned=created\"
    Else
      lifeStream.WriteLine \"owned=attached\"
      lifeStream.WriteLine \"closed-documents=\" & CStr(lifeClosed)
    End If
    lifeStream.WriteLine \"quit-error=\" & CStr(lifeCode)
    lifeStream.WriteLine \"end=1\"
    lifeStream.Close
    fso.MoveFile lifeResult & \".tmp\", lifeResult
    WScript.Quit 0
  End If
  If fso.FileExists(lifeCmdRequest) Then
    lifeVerb = \"\"
    On Error Resume Next
    Set lifeStream = fso.OpenTextFile(lifeCmdRequest, 1)
    If Not lifeStream.AtEndOfStream Then lifeVerb = UCase(Trim(Replace(Replace(lifeStream.ReadAll, vbCr, \"\"), vbLf, \"\")))
    lifeStream.Close
    fso.DeleteFile lifeCmdRequest
    Err.Clear
    On Error GoTo 0
    VBSDebug \"wait loop: command \" & lifeVerb
    lifeCmdError = 0
    If lifeVerb = \"SHOW\" Then
      On Error Resume Next
      Err.Clear
      app.Visible = True
      app.WindowState = 3
      lifeCmdError = Err.Number
      Err.Clear
      If lifeHandle = 0 Then lifeHandle = OwnedWindowHandle(app)
      On Error GoTo 0
    ElseIf lifeVerb <> \"RESUME\" Then
      lifeCmdError = -1
    End If
    ' Answered BEFORE RESUME's SendCommand, which may only return once the
    ' resumed session has ended: alfe waits for RESUMED, not for this file.
    Set lifeStream = fso.CreateTextFile(lifeCmdResult & \".tmp\", True)
    lifeStream.WriteLine \"verb=\" & lifeVerb
    lifeStream.WriteLine \"error=\" & CStr(lifeCmdError)
    lifeStream.WriteLine \"hwnd=\" & CStr(lifeHandle)
    lifeStream.WriteLine \"end=1\"
    lifeStream.Close
    fso.MoveFile lifeCmdResult & \".tmp\", lifeCmdResult
    If lifeVerb = \"RESUME\" Then
      ' Two escapes end an active command; then ALFE-RESUME in the document
      ' the run loaded into, else in the active one.
      On Error Resume Next
      Err.Clear
      Set lifeCmdDoc = doc
      lifeCmdDoc.SendCommand Chr(27) & Chr(27)
      Err.Clear
      lifeCmdDoc.SendCommand \"ALFE-RESUME \"
      If Err.Number <> 0 Then
        AppendLine errFile, \"BRIDGE: RESUME in the run's document failed (\" & Err.Number & \" \" & Err.Description & \"); trying the active one\"
        Err.Clear
        Set lifeCmdDoc = app.ActiveDocument
        lifeCmdDoc.SendCommand Chr(27) & Chr(27)
        Err.Clear
        lifeCmdDoc.SendCommand \"ALFE-RESUME \"
      End If
      If Err.Number <> 0 Then AppendLine errFile, \"ERROR COM bridge: RESUME failed (\" & Err.Number & \" \" & Err.Description & \")\"
      Err.Clear
      Set lifeCmdDoc = Nothing
      On Error GoTo 0
    End If
  End If
  If fso.FileExists(statusFile) Then
    ' The runtime truncates, then writes status.txt: an empty file, or one
    ' being replaced, must not end the bridge with \"Input past end of file\".
    lifeCode = \"\"
    On Error Resume Next
    Set lifeStream = fso.OpenTextFile(statusFile, 1)
    If Err.Number = 0 Then
      If Not lifeStream.AtEndOfStream Then lifeCode = Trim(Replace(Replace(lifeStream.ReadAll, vbCr, \"\"), vbLf, \"\"))
      lifeStream.Close
    End If
    Err.Clear
    On Error GoTo 0
    If lifeCode = \"STOPPED\" And Not created Then
      lifeClosed = CloseRunDocuments()
      On Error Resume Next
      If Not IsEmpty(lifeWasVisible) Then app.Visible = lifeWasVisible
      Err.Clear
      On Error GoTo 0
      Set lifeStream = fso.CreateTextFile(lifeResult & \".tmp\", True)
      lifeStream.WriteLine \"contract=2\"
      lifeStream.WriteLine \"owned=attached\"
      lifeStream.WriteLine \"closed-documents=\" & CStr(lifeClosed)
      lifeStream.WriteLine \"quit-error=0\"
      lifeStream.WriteLine \"end=1\"
      lifeStream.Close
      fso.MoveFile lifeResult & \".tmp\", lifeResult
      WScript.Quit 0
    End If
  End If
  lifeTick = lifeTick + 1
  If lifeTick Mod 20 = 0 Then
    ' alfe gone (killed): close as alfe would have asked -- a created CAD is
    ' quit, an attached one keeps its own documents and is released.
    If Not IsEmpty(lifeAlfePid) Then
      If lifeAlfePid > 0 Then
        If Not ProcessAlive(lifeAlfePid) Then
          AppendLine errFile, \"BRIDGE: alfe (pid \" & lifeAlfePid & \") is gone; closing\"
          Set lifeStream = fso.CreateTextFile(lifeRequest, True)
          lifeStream.Close
        End If
      End If
    End If
    ' The CAD gone (crashed): nothing left to bridge; alfe sees this exit.
    If Not IsEmpty(lifeCadPid) Then
      If lifeCadPid > 0 Then
        If Not ProcessAlive(lifeCadPid) Then
          AppendLine errFile, \"ERROR COM bridge: the CAD process (pid \" & lifeCadPid & \") is gone\"
          WScript.Quit 6
        End If
      End If
    End If
  End If
  WScript.Sleep 100
Loop
")

(defparameter *com-runtime-trust-vbs*
  "Dim originalTrustedPaths, bridgeTrustChanged
bridgeTrustChanged = False
Sub RestoreBridgeTrust()
  If bridgeTrustChanged Then
    Call doc.SetVariable(\"TRUSTEDPATHS\", originalTrustedPaths)
    bridgeTrustChanged = False
  End If
End Sub
' Approve only this invocation's runtime directory, preserving SECURELOAD.
originalTrustedPaths = doc.GetVariable(\"TRUSTEDPATHS\")
Call doc.SetVariable(\"TRUSTEDPATHS\", originalTrustedPaths & \";\" & Replace(fso.GetParentFolderName(runFile), \"\\\", \"/\") & \"/...\")
bridgeTrustChanged = True

")

(defparameter *owned-com-ready-vbs*
  "' What holds a CAD busy -- usually a modal dialog -- goes beside the run, as
' busy-windows.txt (alfe-com-open-before-quiescent).
' Busy with no dialog: what does the CAD itself say is running? Each read
' may be refused while busy; the refusal is reported too.
Sub LogBusyState(a, label)
  Dim docs, cmds, active, e
  docs = \"?\"
  cmds = \"?\"
  active = \"?\"
  e = \"\"
  On Error Resume Next
  Err.Clear
  docs = CStr(a.Documents.Count)
  If Err.Number <> 0 Then e = e & \" docs:\" & Err.Number
  Err.Clear
  cmds = CStr(a.ActiveDocument.GetVariable(\"CMDNAMES\"))
  If Err.Number <> 0 Then e = e & \" cmdnames:\" & Err.Number
  Err.Clear
  active = CStr(a.ActiveDocument.GetVariable(\"CMDACTIVE\"))
  If Err.Number <> 0 Then e = e & \" cmdactive:\" & Err.Number
  Err.Clear
  On Error GoTo 0
  AppendLine errFile, \"COM.BUSY.STATE.\" & label & \"=documents=\" & docs & \" CMDNAMES=\" & cmds & \" CMDACTIVE=\" & active & \" errors=\" & Trim(e)
End Sub
Sub ListBusyWindows(report)
  If lifeCadPid > 0 Then
    On Error Resume Next
    lifeShell.Run \"powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \" & Chr(34) & lifeHelper & Chr(34) & \" -Operation Windows -ProcessId \" & CStr(lifeCadPid) & \" -ReportFile \" & Chr(34) & fso.BuildPath(lifeRoot, report) & Chr(34), 0, True
    On Error GoTo 0
    AppendLine errFile, \"COM.BUSY.WINDOWS=\" & fso.BuildPath(lifeRoot, report)
  End If
End Sub
Function OwnedComIsReady(a, secs)
  Dim deadline, state, idle, problem, detail, started, listed
  started = Timer
  listed = False
  deadline = DateAdd(\"s\", secs, Now)
  OwnedComIsReady = False
  Do
    Set state = Nothing
    idle = False
    On Error Resume Next
    Err.Clear
    Set state = a.GetAcadState
    If Err.Number = 0 Then idle = state.IsQuiescent
    problem = Err.Number
    detail = Err.Description
    Err.Clear
    On Error GoTo 0
    If problem = 0 And idle Then
      OwnedComIsReady = True
      VBSDebug \"COM application quiescent after \" & Round(Timer - started, 1) & \" s\"
      Exit Function
    End If
    ' No document at all (BricsCAD V27 on its start page, attached to):
    ' never quiescent there, measured -- the job drawing opened next is what
    ' gives it one. A refused read is not taken for zero.
    If problem = 0 Then
      On Error Resume Next
      Err.Clear
      If a.Documents.Count = 0 Then
        If Err.Number = 0 Then
          On Error GoTo 0
          OwnedComIsReady = True
          VBSDebug \"COM application has no document after \" & Round(Timer - started, 1) & \" s: ready to open one\"
          Exit Function
        End If
      End If
      Err.Clear
      On Error GoTo 0
    End If
    If Now >= deadline Then Exit Do
    ' Busy for a minute: look now, while the CAD is surely still there.
    If Not listed And Timer - started > 60 Then
      ListBusyWindows \"busy-windows.txt\"
      LogBusyState a, \"MINUTE\"
      listed = True
    End If
    WScript.Sleep 250
  Loop
  AppendLine errFile, \"COM.READY.ERROR=\" & problem & \" \" & detail
  AppendLine errFile, \"COM.READY.WAITED=\" & Round(Timer - started, 1) & \" of \" & secs & \" s\"
End Function
' A slow start is still a start: the wait for quiescence gets what is left of
' the READY timeout (the user's statement of how long a start may take), not
' a fixed 30 s that PF5S26BT's AutoCAD overran (alfe-com-open-before-quiescent).
If Not OwnedComIsReady(app, BudgetSecs(86400)) Then
  ' And at the end, beside the one-minute snapshot (empty if the CAD is gone).
  ListBusyWindows \"busy-windows-end.txt\"
  LogBusyState app, \"END\"
  AppendLine errFile, \"ERROR COM bridge: COM application did not become quiescent before opening the job drawing\"
  If created Then
    On Error Resume Next
    app.Quit
    On Error GoTo 0
  End If
  WScript.Quit 4
End If
")

(defun instrument-owned-com-bridge (text path &key before-close-vbs trust-runtime-p)
  "Retain the exact COM object and validate its PID plus creation time on exit."
  ;; The READY budget is VBScript, spliced in as code (the placeholders that
  ;; follow are values, quote-doubled): its ${READY_SECS} is filled later.
  (setf text (uiop:frob-substrings text '("${READY_BUDGET}") *cad-ready-budget-vbs*))
  (let* ((document-start (or (search "Dim docReady, docAttempt" text)
                             (error "Cannot locate COM drawing open boundary.")))
         ;; Identity first, as soon as the application answers: before the
         ;; plug-in's after-app lines and AutoCAD's WaitQuiescent, so a
         ;; created CAD that never gets ready can still be ended (rule 3;
         ;; autocad-com-bootstrap-timeout-leaves-detached-engine). A bridge
         ;; without that slot (a test fixture) captures at the document.
         (capture-start (let ((slot (search "${PLUGIN_AFTER_APP}" text)))
                          (if (and slot (< slot document-start)) slot document-start)))
         (text (concatenate 'string (subseq text 0 capture-start)
                            *owned-com-watch-vbs* *owned-com-capture-vbs*
                            (subseq text capture-start document-start)
                            *owned-com-ready-vbs*
                            *owned-com-snapshot-vbs*
                            (subseq text document-start)))
         (marker "${PLUGIN_BEFORE_LOAD}")
         (before (search marker text))
         (end (search "WScript.Quit 0" text :from-end t))
         (helper (merge-pathnames "owned-cad-process.ps1" path)))
    (unless (and before end (< before end))
      (error "Cannot locate the COM bridge lifecycle boundaries."))
    (with-open-file (out helper :direction :output :if-exists :supersede
                                :if-does-not-exist :create :external-format :utf-8)
      (write-string *owned-cad-process-script* out))
    (let ((wait *owned-com-wait-vbs*)
          (before-close-vbs (or before-close-vbs
                                (and trust-runtime-p
                                     (format nil "    Call RestoreBridgeTrust()~%")))))
      (when before-close-vbs
        ;; Restore bridge-owned settings while its exact document still lives,
        ;; both on an explicit close request and on an attached STOPPED exit.
        (dolist (marker '("      Set lifeStream = fso.CreateTextFile"
                          "    lifeCode = 0"))
          (let ((position (search marker wait)))
            (unless position (error "Missing owned-close restoration boundary."))
            (setf wait (concatenate 'string (subseq wait 0 position)
                                   before-close-vbs (subseq wait position))))))
      (concatenate 'string (subseq text 0 before)
                   (if trust-runtime-p *com-runtime-trust-vbs* "")
                   (subseq text before end) wait
                   (subseq text (+ end (length "WScript.Quit 0")))))))

(defun run-owned-cad-helper (workdir &key (grace 20) (kill-timeout 10)
                                          (launcher #'uiop:launch-program))
  "Run the helper's Finish on the identity the bridge captured: wait GRACE
seconds for that process to exit, terminate it if it has not, wait up to
KILL-TIMEOUT seconds for it to be gone, and write owned-cad-cleanup.txt.
The helper bounds itself; it is still polled, and stopped past its bound
plus a margin, so a PowerShell that hangs cannot hang alfe. Returns its
exit code, or NIL when it had to be stopped."
  (let* ((info (funcall launcher
                        (list "powershell" "-NoProfile" "-NonInteractive"
                              "-ExecutionPolicy" "Bypass"
                              "-File" (uiop:native-namestring
                                       (merge-pathnames "owned-cad-process.ps1" workdir))
                              "-Operation" "Finish"
                              "-IdentityFile" (uiop:native-namestring
                                               (merge-pathnames "owned-cad-process.json" workdir))
                              "-ReportFile" (uiop:native-namestring
                                             (merge-pathnames "owned-cad-cleanup.txt" workdir))
                              "-GraceSeconds" (princ-to-string grace)
                              "-KillSeconds" (princ-to-string kill-timeout))
                        :output nil :error-output nil))
         (bound (+ grace kill-timeout 30))
         (start (get-internal-real-time)))
    (loop while (and (ignore-errors (uiop:process-alive-p info))
                     (< (%elapsed-seconds start) bound))
          do (sleep 0.2))
    (prog1 (launcher-exit-code info)
      (kill-engine-process info))))

(defun %parse-quit-error (answer)
  (let ((text (key-value answer "quit-error")))
    (or (and text (ignore-errors (parse-integer text))) text)))

(defun close-owned-com-bridge (workdir &key (quit-timeout 30) (grace 20) (kill-timeout 10)
                                            bridge-process-info
                                            (helper #'run-owned-cad-helper))
  "Ask the retained startup bridge to close what it owns, then make sure the
process it created is gone. Returns a plist:
  :OWNED        :CREATED, or :ATTACHED (an attached CAD is released, never
                closed, and the helper does not run);
  :QUIT-ERROR   the bridge's Err.Number for Close/Quit, or :NO-ANSWER when
                it did not answer within QUIT-TIMEOUT (a Quit blocked on a
                dialog, a dead bridge): the bridge is then stopped and the
                helper runs with no grace;
  :CLEANUP      the helper's report, an alist (NIL when it wrote none);
  :DISAPPEARED  true only when that report proves the created process gone;
  :FAILURE      NIL, or the code of a failed cleanup.
Signals :OWNED-CAD-CLOSE-TIMEOUT only when the bridge neither answered nor
recorded a created CAD: nothing then says what it owns, so nothing is ended.
HELPER is RUN-OWNED-CAD-HELPER's stand-in for the tests."
  (let ((request (merge-pathnames "close-owned.request" workdir))
        (result (merge-pathnames "close-owned.result" workdir))
        (identity (merge-pathnames "owned-cad-process.json" workdir))
        (report (merge-pathnames "owned-cad-cleanup.txt" workdir))
        (start (get-internal-real-time))
        (answer nil))
    (with-open-file (out request :direction :output :if-exists :supersede
                                 :if-does-not-exist :create)
      (write-line "CLOSE" out))
    (loop
      (setf answer (read-key-value-file result))
      (when (or answer (>= (%elapsed-seconds start) quit-timeout))
        (return))
      (when (and bridge-process-info
                 (not (ignore-errors (uiop:process-alive-p bridge-process-info))))
        ;; The bridge is gone: one last look, it may have answered as it went.
        (setf answer (read-key-value-file result))
        (return))
      (sleep 0.1))
    (let ((owned (cond (answer (if (equal (key-value answer "owned") "attached")
                                   :attached :created))
                       ((present-file identity) :created))))
      (unless owned
        (error 'backend-protocol-error :backend :cad :phase :shutdown
               :code :owned-cad-close-timeout
               :message "The CAD bridge did not answer the close request and recorded no CAD it created."))
      (when (eq owned :attached)
        (return-from close-owned-com-bridge
          (list :owned :attached :quit-error (%parse-quit-error answer)
                :cleanup nil :disappeared nil :failure nil)))
      (unless answer
        ;; Stop the bridge before ending its CAD: a Quit that returns once the
        ;; process is gone must not have it write an answer nobody awaits.
        (kill-engine-process bridge-process-info))
      (funcall helper workdir :grace (if answer grace 0) :kill-timeout kill-timeout)
      (let* ((cleanup (read-key-value-file report))
             (outcome (key-value cleanup "outcome"))
             (gone (equal (key-value cleanup "disappeared") "1")))
        (list :owned :created
              :quit-error (if answer (%parse-quit-error answer) :no-answer)
              :cleanup cleanup
              :disappeared gone
              :failure (cond ((null cleanup) :owned-cad-cleanup-unreported)
                             ;; gone, but only through its termination: a bad
                             ;; shutdown (alfe-cad-lifecycle-rules, rule 2)
                             ((and gone (equal outcome "forced")) :owned-cad-forced)
                             (gone nil)
                             ((member outcome '("identity-mismatch" "identity-uncertain")
                                      :test #'equal)
                              :owned-cad-identity-uncertain)
                             ((equal outcome "error") :owned-cad-cleanup-error)
                             (t :owned-cad-survived)))))))

;;; --- the frontier and the cleanup report ----------------------------

(defun %results-word (outcome)
  (cond ((null outcome) "unknown")
        ((null (getf outcome :result-files)) "unchecked")
        ((getf outcome :results-ok) "ok")
        (t "incomplete")))

(defun owned-close-frontier-pairs (backend workdir outcome)
  "The KEY=VALUE pairs of the frontier: what was recorded before the CAD that
this run created was asked to go. OUTCOME is ALFE.BACKEND:*RECORDED-OUTCOME*;
NIL (frontier=absent) when the run ended before deciding one."
  (append
   `(("contract" . ,*owned-cad-close-contract*)
     ("backend" . ,(string-downcase (princ-to-string backend)))
     ("invocation" . ,(and workdir (uiop:native-namestring workdir)))
     ("recorded-utc" . ,(%utc-timestamp))
     ("restored" . "acknowledged")
     ("frontier" . ,(if outcome "recorded" "absent"))
     ("script-status" . ,(if outcome
                             (string-downcase (princ-to-string (getf outcome :status)))
                             "unknown"))
     ("script-exit-code" . ,(and outcome (getf outcome :exit-code)))
     ("results" . ,(%results-word outcome)))
   (loop for file in (and outcome (getf outcome :result-files))
         for i from 1
         collect (cons (format nil "result-file-~D" i)
                       (format nil "~(~A~) ~D ~A" (getf file :status)
                               (or (getf file :size) 0) (getf file :path))))))

(defun %owned-cleanup-word (close)
  (cond ((eq (getf close :owned) :attached) "released")
        ((getf close :failure) (string-downcase (princ-to-string (getf close :failure))))
        (t "ok")))

(defun owned-cleanup-report-pairs (frontier close)
  "The cleanup report: the FRONTIER pairs, then what the close did -- the
bridge's answer, and the helper's report prefixed cleanup- -- then the
verdict, cleanup=ok|released|<failure>."
  (append frontier
          `(("owned" . ,(string-downcase (princ-to-string (getf close :owned))))
            ("quit-error" . ,(let ((q (getf close :quit-error)))
                               (if (eq q :no-answer) "no-answer" q))))
          (loop for (key . value) in (getf close :cleanup)
                collect (cons (concatenate 'string "cleanup-" key) value))
          `(("cleanup" . ,(%owned-cleanup-word close)))))

(defun %abnormal-exit-code-p (cleanup)
  "True when the exit code in CLEANUP is an NTSTATUS error (0x8xxxxxxx and
up): a crash, as far as a code can say. Only the log level depends on it."
  (let ((code (ignore-errors (parse-integer (or (key-value cleanup "exit-code") "")))))
    (and code (>= code #x80000000))))

(defun %log-owned-cleanup (backend close)
  (let* ((cleanup (getf close :cleanup))
         (pid (key-value cleanup "pid"))
         (outcome (key-value cleanup "outcome"))
         (hex (let ((h (key-value cleanup "exit-code-hex"))) (and h (plusp (length h)) h))))
    (cond ((eq (getf close :owned) :attached)
           (log-verbose "backend ~(~A~): released the attached CAD (not closed)" backend))
          ((getf close :failure) nil)   ; the error says it
          ((or (equal outcome "forced") (%abnormal-exit-code-p cleanup))
           (log-warn "backend ~(~A~): the CAD this run created (pid ~A) ~:[exited~;was terminated~]~@[ ~
with code ~A~] after the results were recorded and the session restored; ~
diagnostic only, the run's result stands"
                     backend pid (equal outcome "forced") hex))
          (t
           (log-verbose "backend ~(~A~): the CAD this run created (pid ~A) is gone (~A~@[, code ~A~])"
                        backend pid outcome hex)))))

(defun %owned-failure-message (failure cleanup)
  (let ((pid (key-value cleanup "pid"))
        (detail (key-value cleanup "detail")))
    (format nil "~A~@[ (pid ~A)~]~@[: ~A~]"
            (ecase failure
              (:owned-cad-survived "The CAD this run created is still running after its termination.")
              (:owned-cad-forced "The CAD this run created did not exit after its Quit; it was terminated.")
              (:owned-cad-identity-uncertain "The CAD this run created cannot be identified with certainty; it was not terminated.")
              (:owned-cad-cleanup-error "The owned CAD cleanup helper failed.")
              (:owned-cad-cleanup-unreported "The owned CAD cleanup helper wrote no report."))
            pid (and detail (plusp (length detail)) detail))))

(defun %pid-start-time (pid)
  "The start time `ps' gives for PID (a string), or NIL when no such process."
  (let ((out (ignore-errors
              (uiop:run-program (list "ps" "-o" "lstart=" "-p" (princ-to-string pid))
                                :output :string :error-output nil
                                :ignore-error-status t))))
    (and out (let ((trimmed (string-trim '(#\Space #\Tab #\Newline #\Return) out)))
               (and (plusp (length trimmed)) trimmed)))))

(defun launched-pid-alive-p (launched)
  "True while the process LAUNCHED, a list (PID START-TIME), runs -- the same
process: a reused PID has another start time."
  (and launched
       (equal (%pid-start-time (first launched)) (second launched))))

(defun end-launched-pid (launched &key (grace *cad-natural-exit-grace*))
  "Give the CAD alfe launched, known by LAUNCHED (PID START-TIME), GRACE
seconds to exit by itself, then terminate it (SIGTERM, then SIGKILL), only
while it is still that process. Returns :EXITED, :TERMINATED, :KILLED or
:SURVIVED; NIL when LAUNCHED is NIL."
  (when launched
    (flet ((wait-gone (seconds)
             (let ((start (get-internal-real-time)))
               (loop while (and (launched-pid-alive-p launched)
                                (< (/ (- (get-internal-real-time) start)
                                      internal-time-units-per-second)
                                   seconds))
                     do (sleep 0.2))
               (not (launched-pid-alive-p launched))))
           (signal-it (signal)
             (when (launched-pid-alive-p launched)
               (ignore-errors
                (uiop:run-program (list "kill" signal (princ-to-string (first launched)))
                                  :ignore-error-status t :output nil :error-output nil)))))
      (cond ((wait-gone grace) :exited)
            ((progn (signal-it "-TERM") (wait-gone *cad-kill-wait*)) :terminated)
            ((progn (signal-it "-KILL") (wait-gone 2)) :killed)
            (t :survived)))))

(defparameter *com-creation-receipt-wait* 120
  "Seconds a failed start waits for a COM bridge still inside CreateObject to
come out of it, before the bridge is ended. CreateObject returns only once
the CAD has registered -- past a short READY timeout, measured on AutoCAD
2022 -- and until then nobody knows which process it is creating: ended in
the call, the bridge leaves a CAD nobody can name
(autocad-com-bootstrap-timeout-leaves-detached-engine).")

(defun com-creation-settled-p (workdir)
  "True once the bridge's com-flags.txt says what CreateObject gave: the
receipt (CREATEDPID=, CREATEDPID.CANDIDATE=) or the flags (CREATED=)."
  (let ((flags (and workdir (merge-pathnames "com-flags.txt" workdir))))
    (and flags (present-file flags)
         (some (lambda (line)
                 (or (uiop:string-prefix-p "CREATEDPID" line)
                     (uiop:string-prefix-p "CREATED=" line)))
               (ignore-errors (uiop:read-file-lines flags))))))

(defun await-com-creation-receipt (workdir bridge-process-info
                                   &key (timeout *com-creation-receipt-wait*))
  "On a failed start, before the COM bridge is ended: while it is still inside
CreateObject (COM-CREATION-SETTLED-P false, the bridge alive), wait up to
TIMEOUT seconds for the call to return, so that the CAD it created has a
receipt to be ended by. Returns T when settled, NIL otherwise."
  (cond ((com-creation-settled-p workdir) t)
        ((not (ignore-errors (uiop:process-alive-p bridge-process-info))) nil)
        (t
         (log-warn "the COM bridge is still inside CreateObject; waiting up to ~D s for the CAD it creates to be known"
                   timeout)
         (let ((begin (get-internal-real-time)))
           (loop
             (when (com-creation-settled-p workdir) (return t))
             (when (or (not (ignore-errors (uiop:process-alive-p bridge-process-info)))
                       (>= (%elapsed-seconds begin) timeout))
               (return (com-creation-settled-p workdir)))
             (sleep 0.5))))))

(defun created-process-receipt (workdir)
  "The CAD the COM bridge recorded right after CreateObject, before it could
answer: (VALUES PID START) from WORKDIR's com-flags.txt -- START the process's
WMI creation time -- when exactly one process appeared, NIL otherwise (none,
several: CREATEDPID.CANDIDATE=, or no CREATEDSTART=)."
  (let ((flags (and workdir (merge-pathnames "com-flags.txt" workdir)))
        (pids '())
        (start nil))
    (when (and flags (present-file flags))
      (dolist (line (uiop:read-file-lines flags))
        (let ((line (string-trim '(#\Return #\Space #\Tab) line)))
          (cond ((uiop:string-prefix-p "CREATEDPID.CANDIDATE=" line)
                 (return-from created-process-receipt nil))
                ((uiop:string-prefix-p "CREATEDPID=" line)
                 (pushnew (subseq line (length "CREATEDPID=")) pids :test #'string=))
                ((uiop:string-prefix-p "CREATEDSTART=" line)
                 (setf start (subseq line (length "CREATEDSTART=")))))))
      (let ((pid (and (= 1 (length pids))
                      (ignore-errors (parse-integer (first pids))))))
        (when (and pid (plusp pid) start (plusp (length start)))
          (values pid start))))))

(defun capture-created-from-receipt (workdir &key (launcher #'uiop:launch-program))
  "Write owned-cad-process.json from the bridge's receipt (CREATED-PROCESS-RECEIPT)
when the bridge was ended before it captured the identity itself -- a start
that timed out while the CAD was still starting
(autocad-com-bootstrap-timeout-leaves-detached-engine: it survived the job).
The helper refuses unless that PID still names the process created at the
receipt's time. Returns T when the identity file exists afterwards."
  (multiple-value-bind (pid start) (created-process-receipt workdir)
    (when pid
      (let ((info (funcall launcher
                           (list "powershell" "-NoProfile" "-NonInteractive"
                                 "-ExecutionPolicy" "Bypass"
                                 "-File" (uiop:native-namestring
                                          (merge-pathnames "owned-cad-process.ps1" workdir))
                                 "-Operation" "Capture"
                                 "-IdentityFile" (uiop:native-namestring
                                                  (merge-pathnames "owned-cad-process.json" workdir))
                                 "-Invocation" (uiop:native-namestring workdir)
                                 "-ProcessId" (princ-to-string pid)
                                 "-ExpectStart" start
                                 "-Evidence" "sole-new-process-receipt")
                           :output (merge-pathnames "owned-cad-capture.log" workdir)
                           :if-output-exists :supersede
                           :error-output :output))
            (begin (get-internal-real-time)))
        (loop while (and (ignore-errors (uiop:process-alive-p info))
                         (< (%elapsed-seconds begin) 60))
              do (sleep 0.2))
        (let ((code (and (not (ignore-errors (uiop:process-alive-p info)))
                         (ignore-errors (uiop:wait-process info)))))
          (kill-engine-process info)
          (when (eql code 3)
            (log-warn "failed start: the CAD recorded by the COM bridge (pid ~D) has already exited" pid)
            (return-from capture-created-from-receipt nil)))
        (or (and (present-file (merge-pathnames "owned-cad-process.json" workdir)) t)
            (progn
              (log-warn "failed start: the CAD recorded by the COM bridge (pid ~D) could not be captured: ~A"
                        pid
                        (let ((text (ignore-errors
                                     (uiop:read-file-string
                                      (merge-pathnames "owned-cad-capture.log" workdir)))))
                          (if (and text (plusp (length (string-trim '(#\Space #\Tab #\Return #\Newline) text))))
                              (string-trim '(#\Space #\Tab #\Return #\Newline) text)
                              "the helper wrote nothing")))
              nil))))))

(defun end-created-com-cad (workdir &key (helper #'run-owned-cad-helper)
                                         (capture #'capture-created-from-receipt))
  "On a failed start: terminate the CAD the COM bridge CREATED, when it had
captured its identity (owned-cad-process.json, written only for a created
CAD -- never for one the bridge attached to) -- or, when the bridge was ended
first, from its receipt (CAPTURE-CREATED-FROM-RECEIPT). The helper revalidates
that identity and ends that process, with no grace: the start has failed,
there is nothing to wait for (alfe-cad-lifecycle-rules, rule 3). Returns the
helper's outcome, or NIL when no CAD was created or captured."
  (when (and workdir
             (not (present-file (merge-pathnames "owned-cad-process.json" workdir)))
             (present-file (merge-pathnames "owned-cad-process.ps1" workdir)))
    (ignore-errors (funcall capture workdir)))
  (when (and workdir (present-file (merge-pathnames "owned-cad-process.json" workdir)))
    (ignore-errors (funcall helper workdir :grace 0 :kill-timeout *cad-kill-wait*))
    (let* ((cleanup (read-key-value-file (merge-pathnames "owned-cad-cleanup.txt" workdir)))
           (outcome (key-value cleanup "outcome")))
      (log-warn "failed start: the CAD the bridge created (pid ~A) ~A"
                (key-value cleanup "pid")
                (cond ((null cleanup) "could not be ended: the helper wrote no report")
                      ((equal (key-value cleanup "disappeared") "1")
                       (format nil "is gone (~A)" outcome))
                      (t (format nil "could not be ended (~A)" outcome))))
      outcome)))

(defun forced-cad-shutdown (backend info &key workdir com-p)
  "After a SECOND Control-C (rule 4): no waiting for a busy CAD. A CAD alfe
launched is killed at once -- the batch process, or the CAD the COM bridge
created (by its captured identity); from a CAD alfe attached to, it only
disconnects: the bridge, which holds the COM reference, is ended. Returns
the batch process's or the created CAD's end."
  (log-warn "backend ~(~A~): forced shutdown (second Control-C)" backend)
  (if com-p
      (progn
        (kill-engine-process info :grace 0 :timeout *cad-kill-wait*)
        (end-created-com-cad workdir))
      (kill-engine-process info :grace 0 :timeout *cad-kill-wait*)))

;;; --cad-exit kill (ALFE.BACKEND:*CAD-EXIT-MODE* :KILL): the run is over and
;;; its results are recorded, so the CAD alfe started is not asked to stop and
;;; quit -- its own exit is what crashes on BricsCAD V26 macOS (SIGSEGV in
;;; BdmModule::uninitApp, a crash report each time) -- it is killed at once.
;;; SIGKILL, not SIGTERM: a GUI CAD may handle SIGTERM by running the same
;;; exit path. Its drawing is left as is (not saved), as a QUIT without saving
;;; would; lock files (.dwl, .dwl2) stay behind.

(defun %kill-engine-now (info)
  "SIGKILL the process INFO and poll, bounded by *CAD-KILL-WAIT*, until it is
gone. Returns :KILLED, :EXITED when it was already gone, :SURVIVED, or NIL
when INFO is NIL."
  (when info
    (if (not (ignore-errors (uiop:process-alive-p info)))
        :exited
        (progn
          (ignore-errors (uiop:terminate-process info :urgent t))
          (let ((start (get-internal-real-time)))
            (loop while (and (ignore-errors (uiop:process-alive-p info))
                             (< (/ (float (- (get-internal-real-time) start))
                                   internal-time-units-per-second)
                                *cad-kill-wait*))
                  do (sleep 0.2)))
          (if (ignore-errors (uiop:process-alive-p info)) :survived :killed)))))

(defun %kill-launched-pid-now (launched)
  "SIGKILL the CAD known by LAUNCHED (PID START-TIME), only while it is still
that process. Returns :KILLED, :EXITED, :SURVIVED, or NIL when LAUNCHED is NIL."
  (when launched
    (if (not (launched-pid-alive-p launched))
        :exited
        (progn
          (ignore-errors
           (uiop:run-program (list "kill" "-KILL" (princ-to-string (first launched)))
                             :ignore-error-status t :output nil :error-output nil))
          (let ((start (get-internal-real-time)))
            (loop while (and (launched-pid-alive-p launched)
                             (< (/ (- (get-internal-real-time) start)
                                   internal-time-units-per-second)
                                *cad-kill-wait*))
                  do (sleep 0.2)))
          (if (launched-pid-alive-p launched) :survived :killed)))))

(defun killed-cad-shutdown (backend info &key workdir com-p launched-pid)
  "The --cad-exit kill shutdown. COM-P: the bridge's forced end (the CAD it
created is ended by its revalidated handle; one it attached to is only
released). Otherwise INFO, the CAD alfe launched, and LAUNCHED-PID, a CAD a
launcher started, are killed at once. A deliberate kill is not a bad
shutdown: only a CAD that survives it signals. Returns how it ended."
  (log-verbose "backend ~(~A~): --cad-exit kill: ending the CAD without its QUIT" backend)
  (if com-p
      (progn
        (kill-engine-process info :grace 0 :timeout *cad-kill-wait*)
        (end-created-com-cad workdir))
      (let* ((engine (%kill-engine-now info))
             (launched (%kill-launched-pid-now launched-pid))
             (outcome (if (member :survived (list engine launched))
                          :survived
                          (or launched engine))))
        (when (eq outcome :survived)
          (error 'backend-protocol-error :backend backend :phase :shutdown
                 :code :cad-survived
                 :message "The CAD alfe started is still running after its kill (--cad-exit kill)."))
        outcome)))

(defun shutdown-cad-session (backend protocol info &key workdir com-p launched-pid frame-class)
  "The shutdown of a CAD session, the same for every CAD
(alfe-cad-lifecycle-rules). COM-P: Windows automation, through the retained
bridge (FINISH-OWNED-COM-SESSION: a created CAD is closed and quit, ended if
it outlives the grace; an attached one gets only the run's documents closed
and is released); INFO is then the bridge. Otherwise INFO is the CAD alfe
launched: it is asked to stop (SHUTDOWN, STOPPED within
*CAD-STOP-ACK-TIMEOUT*), its script closes the drawing without saving and
quits, and it has *CAD-NATURAL-EXIT-GRACE* seconds to exit -- or none when
the stop was not acknowledged -- before it is terminated. FRAME-CLASS, on
MS-Windows, names its main window's class: still running
*CAD-CLOSE-FRAME-AFTER* seconds into that grace, it is asked to close that
window (CLOSE-CAD-FRAME), as a user would.

Signals, after INFO is gone, the first problem: the stop not acknowledged,
the owned close's failure, or a CAD that had to be terminated -- a bad
shutdown, which the CLI reports only when the script succeeded."
  (when alfe.backend:*forced-shutdown*
    (return-from shutdown-cad-session
      (progn (end-launched-pid launched-pid :grace 0)
             (forced-cad-shutdown backend info :workdir workdir :com-p com-p))))
  (when (eq alfe.backend:*cad-exit-mode* :kill)
    (return-from shutdown-cad-session
      (killed-cad-shutdown backend info :workdir workdir :com-p com-p
                                        :launched-pid launched-pid)))
  (let ((stop-error nil)
        (outcome nil))
    (unwind-protect
         (when protocol
           (handler-case
               (if com-p
                   (finish-owned-com-session protocol workdir :backend backend
                                                              :bridge-process-info info)
                   (progn
                     (alfe.protocol.file:send-control protocol :shutdown)
                     (unless (alfe.protocol.file:wait-for-status
                              protocol alfe.protocol.file:+status-stopped+
                              :timeout *cad-stop-ack-timeout*)
                       (error 'backend-protocol-error :backend backend :phase :shutdown
                              :code :shutdown-timeout
                              :message (format nil "The CAD did not acknowledge the shutdown within ~D s."
                                               *cad-stop-ack-timeout*)))))
             (error (condition) (setf stop-error condition))))
      ;; --script-line: the script runs its lines once the session has
      ;; ended; the natural-exit grace starts after them
      (unless (or com-p stop-error alfe.backend:*forced-shutdown*)
        (%wait-for-script-lines workdir info launched-pid))
      (setf outcome
            (kill-engine-process info
                                 ;; the bridge answers and exits; a CAD that
                                 ;; acknowledged the stop quits by itself;
                                 ;; a forced shutdown waits for nothing
                                 :grace (cond (alfe.backend:*forced-shutdown* 0)
                                              (com-p *cad-stop-ack-timeout*)
                                              (stop-error 0)
                                              (t *cad-natural-exit-grace*))
                                 :timeout *cad-kill-wait*
                                 ;; a launched CAD whose QUIT left it running
                                 ;; (BricsCAD V27): close its window
                                 :nudge (when (and frame-class (not com-p) (windows-p))
                                          (lambda ()
                                            (let ((pid (ignore-errors (uiop:process-info-pid info))))
                                              (when (close-cad-frame workdir pid frame-class)
                                                (log-verbose "backend ~(~A~): the CAD (pid ~D) still runs ~D s after its session ended; its window was asked to close"
                                                             backend pid *cad-close-frame-after*)))))
                                 :nudge-after *cad-close-frame-after*))
      ;; forced while the close was under way: the created CAD goes too
      (when (and com-p alfe.backend:*forced-shutdown*)
        (end-created-com-cad workdir))
      ;; a CAD launched by a launcher that already exited (macOS AppleScript):
      ;; it quits itself after its session; give it the same grace
      (when launched-pid
        (let ((launched (end-launched-pid launched-pid
                                          :grace (cond (alfe.backend:*forced-shutdown* 0)
                                                       (stop-error 0)
                                                       (t *cad-natural-exit-grace*)))))
          (unless (eq launched :exited)
            (setf outcome launched)))))
    (when stop-error
      (error stop-error))
    (when (and (not com-p) (member outcome '(:terminated :killed :survived)))
      (error 'backend-protocol-error :backend backend :phase :shutdown
             :code (if (eq outcome :survived) :cad-survived :cad-terminated)
             :message (if (eq outcome :survived)
                          "The CAD alfe started is still running after its termination."
                          (format nil "The CAD alfe started did not exit within ~D s of its QUIT; it was terminated."
                                  *cad-natural-exit-grace*))))
    outcome))

(defun finish-owned-com-session (protocol workdir &key (backend :cad) bridge-process-info
                                                       (close #'close-owned-com-bridge))
  "The Windows COM-automation shutdown, contract 2, in its order:
1. the live CAD restores the session and acknowledges RESTORED within
   *CAD-STOP-ACK-TIMEOUT*;
2. the FRONTIER is written, owned-close-frontier.txt;
3. the bridge closes what it owns: a CAD this run created is quit and proved
   gone -- ended by its revalidated handle if it outlives the grace; one it
   attached to gets only the run's documents closed, and is released;
4. the cleanup report, ALFE.BACKEND:*CLEANUP-REPORT-FILE-NAME*, is written,
   and only then the first problem signals: the restoration not
   acknowledged, or the close's failure -- a forced end included.
The close happens even when the restoration was not acknowledged: alfe ends
a CAD it started whatever happens (alfe-cad-lifecycle-rules, rule 2). These
are bad shutdowns, which the CLI reports only when the script succeeded. The
CAD's own exit code is logged, never signalled. Returns CLOSE's plist."
  (let* ((restore-error (handler-case
                            (progn (alfe.protocol.file::prepare-cad-shutdown
                                    protocol :timeout *cad-stop-ack-timeout*)
                                   nil)
                          (error (condition) condition)))
         (frontier (owned-close-frontier-pairs backend workdir
                                               alfe.backend:*recorded-outcome*)))
    (when restore-error
      (setf frontier (mapcar (lambda (pair)
                               (if (equal (car pair) "restored")
                                   (cons "restored" "not-acknowledged")
                                   pair))
                             frontier)))
    (when workdir
      (write-key-value-file (merge-pathnames "owned-close-frontier.txt" workdir) frontier))
    (let ((result (funcall close workdir :bridge-process-info bridge-process-info)))
      (when workdir
        (write-key-value-file (merge-pathnames alfe.backend:*cleanup-report-file-name* workdir)
                              (owned-cleanup-report-pairs frontier result)))
      (%log-owned-cleanup backend result)
      (when restore-error
        (error restore-error))
      (let ((failure (getf result :failure)))
        (when failure
          (error 'backend-protocol-error :backend backend :phase :shutdown :code failure
                 :message (%owned-failure-message failure (getf result :cleanup))
                 :details (list :workdir workdir :cleanup (getf result :cleanup)))))
      result)))


;;; --- A CAD crash's evidence (alfe-cad-crash-report-collection) --------
;;;
;;; When a CAD this run owned ends badly, what Windows kept of its crash --
;;; the Application-log crash events (WER 1000, and 1001 by its report id),
;;; the CrashDumps <exe>.<pid>.dmp, the WER report folder -- is copied into
;;; the workdir's crash/ directory before anything is cleaned up, and the
;;; log says what crashed and where. Attribution is by the process's PID AND
;;; creation time (event 1000's ProcessCreationTime): never by a name or a
;;; nearby time alone. Nothing is moved, deleted or submitted. The run's exit
;;; status is not changed: a failed run stays failed, with the evidence.

(defparameter *crash-collection-wait* 10
  "Seconds the collector waits for WER's crash event after the CAD is gone.")

(defparameter *crash-collection-bound* 120
  "Seconds the whole collection may take (copying large dumps included).")

(defparameter *collect-cad-crash-script* "param([int]$ProcessId,[string]$StartTicks='',[string]$NotBeforeTicks='',[string]$OutDir,[int]$WaitSeconds=10,[Int64]$MaxBytes=1073741824)
# Collect the crash evidence of ONE process, the CAD this alfe run owned:
# the Application-log crash events whose ProcessId and ProcessCreationTime
# are that process's (WER event 1000; 1001 by its report id), the
# CrashDumps <exe>.<pid>.dmp written since it started, and the WER report
# folder event 1001 names. Copies go to OutDir; nothing is moved, deleted
# or submitted. Writes OutDir\\crash-manifest.txt (key=value). Exit 0: a
# crash was attributed; 2: none; 1: the collection itself failed.
$ErrorActionPreference='Stop'
$m=[ordered]@{contract='1';pid=[string]$ProcessId;'start-ticks'=$StartTicks;'not-before-ticks'=$NotBeforeTicks;crashed='0';attribution='';'exception-code'='';'faulting-module'='';'app-name'='';'app-path'='';'report-id'='';'report-folder'='';'event-time-utc'='';items='0';'copied-bytes'='0';complete='1';problems=''}
$problems=New-Object System.Collections.Generic.List[string]
function Note([string]$t){$problems.Add($t)}
function Save(){
 $m.problems=($problems -join '; ')
 if($problems.Count -gt 0){$m.complete='0'}
 $lines=@(); foreach($k in $m.Keys){$lines+=('{0}={1}' -f $k,(([string]$m[$k]) -replace \"[`r`n]+\",' '))}
 $lines+='end=1'
 $tmp=Join-Path $OutDir 'crash-manifest.txt.tmp'
 [IO.File]::WriteAllLines($tmp,[string[]]$lines,(New-Object Text.UTF8Encoding($false)))
 Move-Item -LiteralPath $tmp -Destination (Join-Path $OutDir 'crash-manifest.txt') -Force
}
$n=0
function CopyItem([string]$source,[string]$kind){
 $script:n++
 $name=('{0:D2}-{1}' -f $script:n,[IO.Path]::GetFileName($source))
 $dest=Join-Path $OutDir $name
 $status='copied'; $size=''; $hash=''
 try{
  $fi=Get-Item -LiteralPath $source
  $size=[string]$fi.Length
  if(([Int64]$m.'copied-bytes' + $fi.Length) -gt $MaxBytes){$status='skipped-size-limit'; Note(\"$source not copied: size limit\")}
  else{
   $done=$false
   for($try=0;$try -lt 10 -and -not $done;$try++){
    try{
     $in=[IO.File]::Open($source,'Open','Read','ReadWrite,Delete')
     try{$out=[IO.File]::Create($dest); try{$in.CopyTo($out)}finally{$out.Dispose()}}finally{$in.Dispose()}
     $done=$true
    }catch{Start-Sleep -Milliseconds 500}
   }
   if(-not $done){$status='locked'; Note(\"$source could not be read\")}
   else{
    $m.'copied-bytes'=[string]([Int64]$m.'copied-bytes' + (Get-Item -LiteralPath $dest).Length)
    if((Get-Item -LiteralPath $dest).Length -ne $fi.Length){$status='partial'; Note(\"$source copied partially\")}
    $hash=(Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
   }
  }
 }catch{$status='error'; Note(\"$source : \"+$_.Exception.Message)}
 $m[('item-{0}' -f $script:n)]=('{0}|{1}|{2}|{3}|{4}|{5}' -f $kind,$status,$size,$hash,$name,$source)
 $m.items=[string]$script:n
}
try{
 New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
 if($StartTicks){$start=[DateTime]::new([Int64]$StartTicks,[DateTimeKind]::Utc)}
 elseif($NotBeforeTicks){$start=[DateTime]::new([Int64]$NotBeforeTicks,[DateTimeKind]::Utc)}
 else{throw 'neither -StartTicks nor -NotBeforeTicks'}
 $fileTime=$start.ToFileTimeUtc()
 # The crash event: WER writes it after the process died, give it a moment.
 $deadline=[DateTime]::UtcNow.AddSeconds($WaitSeconds)
 $crash=$null
 do{
  try{
   $crash=Get-WinEvent -FilterHashtable @{LogName='Application';Id=1000;StartTime=$start.ToLocalTime().AddSeconds(-5)} -ErrorAction Stop |
     Where-Object {
      $p=$_.Properties
      $p.Count -gt 9 -and [int64]$p[8].Value -eq $ProcessId -and (
       ($StartTicks -and [Math]::Abs([int64]$p[9].Value - $fileTime) -lt 10000000) -or
       ((-not $StartTicks) -and [int64]$p[9].Value -ge $fileTime))
     } | Select-Object -First 1
  }catch{ if($_.Exception.Message -notmatch 'No events were found|Aucun'){Note('event log: '+$_.Exception.Message)} }
  if(-not $crash){Start-Sleep -Milliseconds 500}
 }while(-not $crash -and [DateTime]::UtcNow -lt $deadline)
 $dumpRoot=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CrashDumps'
 $dumps=@()
 if(Test-Path -LiteralPath $dumpRoot){
  $dumps=@(Get-ChildItem -LiteralPath $dumpRoot -File | Where-Object {$_.Name -match ('\\.'+$ProcessId+'\\.dmp$') -and $_.LastWriteTimeUtc -ge $start})
 }
 if($crash){
  $p=$crash.Properties
  $m.crashed='1'
  $m.attribution=$(if($StartTicks){'event-pid-and-creation-time'}else{'event-pid-created-after-launch'})
  $m.'app-name'=[string]$p[0].Value; $m.'faulting-module'=[string]$p[3].Value
  $m.'exception-code'=('0x'+([string]$p[6].Value).ToUpper()); $m.'app-path'=[string]$p[10].Value
  $m.'report-id'=[string]$p[12].Value; $m.'event-time-utc'=$crash.TimeCreated.ToUniversalTime().ToString('o')
  $text=@($crash.Message)
  $report=$null
  if($m.'report-id'){
   try{
    $report=Get-WinEvent -FilterHashtable @{LogName='Application';Id=1001;StartTime=$crash.TimeCreated.AddSeconds(-5)} -ErrorAction Stop |
      Where-Object {$_.Properties.Count -gt 19 -and [string]$_.Properties[19].Value -eq $m.'report-id'} | Select-Object -First 1
   }catch{}
  }
  if($report){
   $text+=$report.Message
   $folder=([string]$report.Properties[16].Value) -replace '^\\\\\\\\\\?\\\\',''
   if($folder -and (Test-Path -LiteralPath $folder)){
    $m.'report-folder'=$folder
    Get-ChildItem -LiteralPath $folder -File | ForEach-Object {CopyItem $_.FullName 'wer-report'}
   }elseif($folder){$m.'report-folder'=$folder; Note(\"WER report folder $folder not found\")}
  }
  [IO.File]::WriteAllText((Join-Path $OutDir 'crash-events.txt'),($text -join \"`r`n----`r`n\"),(New-Object Text.UTF8Encoding($false)))
 }elseif($dumps.Count -gt 0){
  $m.crashed='1'; $m.attribution='dump-name-pid-written-after-start'
 }
 foreach($d in $dumps){CopyItem $d.FullName 'crash-dump'}
 # Autodesk's own crash reporter (CER) keeps AutoCAD's reports apart from
 # WER, in numbered folders that do not name the process: listed, never
 # claimed nor copied.
 $cer=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Autodesk\\CER'
 $m.'cer-candidates'='0'
 if(Test-Path -LiteralPath $cer){
  $c=@(Get-ChildItem -LiteralPath $cer -Directory | ForEach-Object {Get-ChildItem -LiteralPath $_.FullName -Directory} | Where-Object {$_.LastWriteTimeUtc -ge $start})
  $m.'cer-candidates'=[string]$c.Count
  for($i=0;$i -lt $c.Count;$i++){$m[('cer-candidate-{0}' -f ($i+1))]=$c[$i].FullName}
 }
 Save
 if($m.crashed -eq '1'){exit 0}else{exit 2}
}catch{
 Note('collection failed: '+$_.Exception.Message)
 try{Save}catch{}
 exit 1
}
")

(defun %dotnet-utc-ticks (universal-time)
  "UNIVERSAL-TIME as .NET UTC ticks (100 ns since 0001-01-01)."
  (+ 621355968000000000
     (* 10000000 (- universal-time (encode-universal-time 0 0 0 1 1 1970 0)))))

(defun record-cad-launch (workdir process-info)
  "Note, in WORKDIR's cad-launch.txt, the PID of the CAD process alfe has just
launched (batch mode: PROCESS-INFO is the CAD) and when, so that its crash can
be attributed: the crash event names a process created after that moment."
  (let ((pid (ignore-errors (uiop:process-info-pid process-info))))
    (when (and workdir pid)
      (ignore-errors
       (write-key-value-file
        (merge-pathnames "cad-launch.txt" workdir)
        `(("pid" . ,(princ-to-string pid))
          ("not-before-ticks" . ,(princ-to-string
                                  (%dotnet-utc-ticks (- (get-universal-time) 5))))))))
    pid))

(defun %json-field (text name)
  "The value of NAME in the flat JSON object TEXT, as a string, or NIL."
  (let* ((key (format nil "\"~A\"" name))
         (at (and text (search key text))))
    (when at
      (let* ((colon (position #\: text :start (+ at (length key))))
             (start (and colon (position-if-not (lambda (c) (member c '(#\Space #\Tab #\" #\Newline #\Return)))
                                                text :start (1+ colon))))
             (end (and start (position-if (lambda (c) (member c '(#\, #\" #\} #\Newline #\Return)))
                                          text :start start))))
        (and start end (subseq text start end))))))

(defun %crash-like-exit-code-p (hex)
  "True for an exit code that is an NTSTATUS error or warning (0x8.......
and up): an exception, a fail-fast, a heap corruption -- not AutoCAD's
customary 0xBABE nor a plain status."
  (let ((code (and hex (plusp (length hex))
                   (ignore-errors (parse-integer (string-left-trim "0xX" hex) :radix 16)))))
    (and code (>= code #x80000000))))

(defun cad-crash-suspect (workdir &key abnormal-p)
  "The CAD of this run whose crash evidence is worth collecting, as a plist
(:PID :START-TICKS | :NOT-BEFORE-TICKS :REASON), or NIL: the COM-created CAD
(its cleanup report, else its captured identity) when its exit code is a
crash's, it had to be ended, or the run ended badly (ABNORMAL-P); the batch
CAD alfe launched (cad-launch.txt) when the run ended badly."
  (let* ((cleanup (read-key-value-file (merge-pathnames "owned-cad-cleanup.txt" workdir)))
         (identity-file (merge-pathnames "owned-cad-process.json" workdir))
         (identity (and (present-file identity-file)
                        (ignore-errors (uiop:read-file-string identity-file))))
         (launch (read-key-value-file (merge-pathnames "cad-launch.txt" workdir))))
    (flet ((int (text) (and text (ignore-errors (parse-integer text)))))
      (cond
        ((and cleanup (int (key-value cleanup "pid")) (key-value cleanup "start-ticks"))
         (let ((reason (cond ((%crash-like-exit-code-p (key-value cleanup "exit-code-hex"))
                              (format nil "exit code ~A" (key-value cleanup "exit-code-hex")))
                             ((equal (key-value cleanup "forced") "1") "it had to be ended")
                             (abnormal-p "the run ended badly"))))
           (when reason
             (list :pid (int (key-value cleanup "pid"))
                   :start-ticks (key-value cleanup "start-ticks")
                   :reason reason))))
        ((and identity (int (%json-field identity "pid")) (%json-field identity "startTicks"))
         (when abnormal-p
           (list :pid (int (%json-field identity "pid"))
                 :start-ticks (%json-field identity "startTicks")
                 :reason "the run ended badly")))
        ((and launch (int (key-value launch "pid")) (key-value launch "not-before-ticks"))
         (when abnormal-p
           (list :pid (int (key-value launch "pid"))
                 :not-before-ticks (key-value launch "not-before-ticks")
                 :reason "the run ended badly")))))))

(defun %crash-manifest-items (manifest)
  (loop for i from 1 to (or (ignore-errors (parse-integer (or (key-value manifest "items") "0"))) 0)
        collect (key-value manifest (format nil "item-~D" i))))

(defun collect-cad-crash-evidence (workdir &key abnormal-p
                                              (launcher #'uiop:launch-program)
                                              (wait *crash-collection-wait*))
  "Collect, into WORKDIR's crash/, the crash evidence of this run's CAD
(CAD-CRASH-SUSPECT), on MS-Windows, and log it. Returns true when a crash was
attributed. Bounded by *CRASH-COLLECTION-BOUND*; never signals."
  (let ((suspect (and workdir (windows-p)
                      (ignore-errors (cad-crash-suspect workdir :abnormal-p abnormal-p)))))
    (when suspect
      (handler-case
          (let* ((script (merge-pathnames "collect-cad-crash.ps1" workdir))
                 (out (uiop:ensure-directory-pathname (merge-pathnames "crash/" workdir)))
                 (pid (getf suspect :pid)))
            (with-open-file (stream script :direction :output :if-exists :supersede
                                           :external-format :utf-8)
              (write-string *collect-cad-crash-script* stream))
            (log-verbose "crash evidence: collecting for the CAD (pid ~D): ~A" pid (getf suspect :reason))
            (let* ((info (funcall launcher
                                  (append
                                   (list "powershell" "-NoProfile" "-NonInteractive"
                                         "-ExecutionPolicy" "Bypass"
                                         "-File" (uiop:native-namestring script)
                                         "-ProcessId" (princ-to-string pid)
                                         "-OutDir" (uiop:native-namestring out)
                                         "-WaitSeconds" (princ-to-string wait))
                                   (if (getf suspect :start-ticks)
                                       (list "-StartTicks" (getf suspect :start-ticks))
                                       (list "-NotBeforeTicks" (getf suspect :not-before-ticks))))
                                  :output nil :error-output nil))
                   (begin (get-internal-real-time)))
              (loop while (and (ignore-errors (uiop:process-alive-p info))
                               (< (%elapsed-seconds begin) *crash-collection-bound*))
                    do (sleep 0.2))
              (when (ignore-errors (uiop:process-alive-p info))
                (log-warn "crash evidence: the collection for the CAD (pid ~D) took more than ~D s; stopped"
                          pid *crash-collection-bound*))
              (kill-engine-process info))
            (let ((manifest (read-key-value-file (merge-pathnames "crash-manifest.txt" out))))
              (let ((cer (loop for i from 1
                               for path = (key-value manifest (format nil "cer-candidate-~D" i))
                               while path collect path)))
                (when cer
                  (log-warn "the Autodesk crash reporter (CER) holds ~D report~:P written since the CAD (pid ~D) started, not attributed to it: ~{~A~^, ~}"
                            (length cer) pid cer)))
              (cond
                ((null manifest)
                 (log-warn "crash evidence: the collector wrote no manifest for the CAD (pid ~D)" pid)
                 nil)
                ((equal (key-value manifest "crashed") "1")
                 (log-warn "the CAD (pid ~D~@[, ~A~]) crashed~@[: exception ~A~]~@[ in ~A~]; its crash evidence (~D file~:P~@[, incomplete: ~A~]) is kept in ~A"
                           pid (key-value manifest "app-name")
                           (key-value manifest "exception-code")
                           (key-value manifest "faulting-module")
                           (length (%crash-manifest-items manifest))
                           (and (equal (key-value manifest "complete") "0")
                                (key-value manifest "problems"))
                           (uiop:native-namestring out))
                 t)
                (t
                 (log-verbose "crash evidence: none for the CAD (pid ~D)~@[ (~A)~]"
                              pid (let ((p (key-value manifest "problems")))
                                    (and p (plusp (length p)) p)))
                 nil))))
        (error (condition)
          (log-warn "crash evidence: the collection failed: ~A" condition)
          nil)))))


;;; --- What a CAD leaves behind, and the dedicated-runner preflight ------
;;; (deferred-alfe-cad-crash-dialogs-and-dedicated-runner-cleanup)

(defun %run-helper-bounded (command bound)
  "Run COMMAND (a list), waiting at most BOUND seconds; its exit code, or NIL."
  (let ((info (uiop:launch-program command :output nil :error-output nil))
        (begin (get-internal-real-time)))
    (loop while (and (ignore-errors (uiop:process-alive-p info))
                     (< (%elapsed-seconds begin) bound))
          do (sleep 0.2))
    (prog1 (launcher-exit-code info)
      (kill-engine-process info))))

(defparameter *close-cad-frame-script* "param([int]$ProcessId,[string]$Class)
# Post WM_CLOSE to the top-level windows of class $Class owned by process
# $ProcessId -- what closing the CAD's window does -- and nothing else.
# Exit 0: asked at least one window; 2: none found; 1: error.
$ErrorActionPreference='Stop'
if(-not $env:TEMP){$env:TEMP=$PSScriptRoot;$env:TMP=$PSScriptRoot}
try{
Add-Type -TypeDefinition @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class AlfeCloseFrame {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport(\"user32.dll\")] static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport(\"user32.dll\")] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport(\"user32.dll\")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport(\"user32.dll\")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  public static int Close(uint pid, string cls) {
    int n = 0;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        var c = new StringBuilder(256); GetClassName(h, c, 256);
        if (c.ToString() == cls && PostMessage(h, 0x0010, IntPtr.Zero, IntPtr.Zero)) n++;
      }
      return true; }, IntPtr.Zero);
    return n;
  }
}
'@
 $n=[AlfeCloseFrame]::Close([uint32]$ProcessId,$Class)
 if($n -gt 0){exit 0}else{exit 2}
}catch{[Console]::Error.WriteLine($_.Exception.Message);exit 1}
")

(defun close-cad-frame (workdir pid frame-class &key (runner #'%run-helper-bounded))
  "Ask the CAD PID to close its main window -- the top-level windows of class
FRAME-CLASS it owns -- with WM_CLOSE, as a user closing it would; nothing is
terminated here. MS-Windows only. T when a window was asked to close."
  (when (and (windows-p) workdir pid frame-class)
    (handler-case
        (let ((script (merge-pathnames "close-cad-frame.ps1" workdir)))
          (with-open-file (out script :direction :output :if-exists :supersede)
            (write-string *close-cad-frame-script* out))
          (eql 0 (funcall runner
                          (list "powershell" "-NoProfile" "-NonInteractive" "-ExecutionPolicy" "Bypass"
                                "-File" (uiop:native-namestring script)
                                "-ProcessId" (princ-to-string pid)
                                "-Class" frame-class)
                          30)))
      (error (condition)
        (log-warn "the CAD's window could not be asked to close: ~A" condition)
        nil))))

(defun end-cad-leftovers (workdir &key abnormal-p
                                     (runner #'%run-helper-bounded))
  "After a CAD of this run ended badly (CAD-CRASH-SUSPECT), and after its
crash evidence was collected: end what it left behind -- its descendants,
created after it in its session by this account (a crash reporter and its
dialog), and the WerFault.exe WER started for it. MS-Windows only. Returns
the number of processes ended."
  (let ((suspect (and workdir (windows-p)
                      (ignore-errors (cad-crash-suspect workdir :abnormal-p abnormal-p)))))
    (when suspect
      (handler-case
          (let ((script (merge-pathnames "owned-cad-process.ps1" workdir))
                (report (merge-pathnames "cad-leftovers.txt" workdir)))
            (unless (probe-file script)
              (with-open-file (out script :direction :output :if-exists :supersede)
                (write-string *owned-cad-process-script* out)))
            (funcall runner
                     (list "powershell" "-NoProfile" "-NonInteractive" "-ExecutionPolicy" "Bypass"
                           "-File" (uiop:native-namestring script)
                           "-Operation" "Descendants"
                           "-ProcessId" (princ-to-string (getf suspect :pid))
                           "-NotBeforeTicks" (or (getf suspect :start-ticks)
                                                 (getf suspect :not-before-ticks))
                           "-ReportFile" (uiop:native-namestring report))
                     60)
            (let* ((pairs (read-key-value-file report))
                   (ended (or (ignore-errors (parse-integer (or (key-value pairs "ended") "")))
                              0))
                   (processes (key-value pairs "processes")))
              (cond ((null pairs)
                     (log-warn "what the CAD (pid ~D) left behind could not be checked" (getf suspect :pid)))
                    ((and processes (plusp (length processes)))
                     (log-warn "the CAD (pid ~D) left ~D process~:*~[es~;~:;es~] behind: ~A"
                               (getf suspect :pid) (or (ignore-errors (parse-integer (key-value pairs "found"))) 0) processes)))
              ended))
        (error (condition)
          (log-warn "what the CAD left behind could not be ended: ~A" condition)
          0)))))

(defparameter *dedicated-runner-preflight-script* "param([string]$ReportFile,[int]$WaitSeconds=15)
# Dedicated CAD runner preflight (opt-in: $ALFE_DEDICATED_CAD_RUNNER=1, for
# CI accounts nothing else uses): before alfe launches a CAD, the CAD and
# crash-reporter processes THIS account still runs -- a previous job's
# residue -- are ended. Owner SID, never a user name; any other account's
# process is left alone. Reported as pid:name:outcome.
$ErrorActionPreference='Stop'
$names='acad.exe','accoreconsole.exe','bricscad.exe','senddmp.exe','bricscad_crash_reporter.exe','werfault.exe'
$me=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$out=@()
try{
 $all=@(Get-CimInstance Win32_Process | Where-Object {$names -contains $_.Name.ToLowerInvariant()})
 $cads=@($all | Where-Object {$_.Name -notmatch '(?i)^werfault\\.exe$'} | ForEach-Object {[int]$_.ProcessId})
 foreach($q in $all){
  $tag=('{0}:{1}' -f $q.ProcessId,$q.Name)
  # WerFault only when it reports for a CAD or reporter, or for a process gone.
  if($q.Name -match '(?i)^werfault\\.exe$'){
   if([string]$q.CommandLine -match '(?i)\\s-p\\s+(\\d+)'){$t=[int]$Matches[1]}else{continue}
   if(-not ($cads -contains $t) -and (Get-Process -Id $t -ErrorAction SilentlyContinue)){continue}
  }
  $owner=$null
  try{$o=Invoke-CimMethod -InputObject $q -MethodName GetOwnerSid; $owner=$o.Sid}catch{}
  if($owner -ne $me){continue}
  try{
   $p=Get-Process -Id ([int]$q.ProcessId) -ErrorAction Stop
   $p.Kill()
   if($p.WaitForExit($WaitSeconds*1000)){$out+=($tag+':ended')}else{$out+=($tag+':survived')}
  }catch{$out+=($tag+':kill-failed')}
 }
}catch{$out+=('query:'+$_.Exception.Message)}
$ended=@($out | Where-Object {$_ -match ':ended$'}).Count
$failed=@($out | Where-Object {$_ -notmatch ':ended$'}).Count
[IO.File]::WriteAllLines($ReportFile,[string[]]@(('found='+$out.Count),('ended='+$ended),('failed='+$failed),('processes='+($out -join ' ')),'end=1'),(New-Object Text.UTF8Encoding($false)))
if($failed -gt 0){exit 1}
exit 0
")

(defun dedicated-runner-preflight (workdir &key (runner #'%run-helper-bounded))
  "With $ALFE_DEDICATED_CAD_RUNNER=1, on MS-Windows: before a CAD is launched,
end the CAD and crash-reporter processes this account still runs -- a
previous job's residue on a CI account nothing else uses. Never for an
attachment (the caller does not call it then). Returns T when it ran."
  (when (and workdir (windows-p)
             (equal (uiop:getenv "ALFE_DEDICATED_CAD_RUNNER") "1"))
    (let ((script (merge-pathnames "dedicated-runner-preflight.ps1" workdir))
          (report (merge-pathnames "dedicated-runner-preflight.txt" workdir)))
      (handler-case
          (progn
            (with-open-file (out script :direction :output :if-exists :supersede)
              (write-string *dedicated-runner-preflight-script* out))
            (funcall runner
                     (list "powershell" "-NoProfile" "-NonInteractive" "-ExecutionPolicy" "Bypass"
                           "-File" (uiop:native-namestring script)
                           "-ReportFile" (uiop:native-namestring report))
                     90)
            (let* ((pairs (read-key-value-file report))
                   (processes (key-value pairs "processes")))
              (cond ((null pairs)
                     (log-warn "dedicated runner preflight: no report"))
                    ((and processes (plusp (length processes)))
                     (log-warn "dedicated runner preflight: ended this account's leftover CAD processes: ~A"
                               processes))
                    (t (log-verbose "dedicated runner preflight: no leftover CAD process")))
              t))
        (error (condition)
          (log-warn "dedicated runner preflight failed: ~A" condition)
          nil)))))
