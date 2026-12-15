;;;; autolisp-front-end/source/backend-bricscad.lisp
;;;;
;;;; The BricsCAD backend — Phase 3 of the alfe rollout. Specified
;;;; by ../issues/closed/alfe-backend-bricscad.issue and the spec's
;;;; "Backend bricscad" section.
;;;;
;;;; BricsCAD's AutoLISP REPL lives behind a GUI, so alfe drives it
;;;; through the file-IPC protocol (alfe-file-protocol.issue): the
;;;; CAD-side runtime (autolisp-remote-io.lsp, reused verbatim)
;;;; consumes stdin.txt / control.txt and publishes status.txt /
;;;; stdout.txt / stderr.txt; the alfe side publishes the request
;;;; lines, polls status, and drains output.
;;;;
;;;; Per-platform launch:
;;;;
;;;;   macOS, batch mode (default):
;;;;     bricscad <template.dwt> [-P <profile>] -B WORKDIR/run.scr
;;;;
;;;;   macOS, automation mode (--mode automation):
;;;;     osascript <emitted .applescript> — injects (load run-common.lsp)
;;;;     into a running or freshly-launched BricsCAD via System Events.
;;;;
;;;;   Linux, batch mode:
;;;;     bricscad <template> -B WORKDIR/run.scr
;;;;     (Linux automation is deferred per the issue.)
;;;;
;;;;   Windows, batch mode (default, when bricscad.exe is found):
;;;;     bricscad.exe /Automation <template> [/p <profile>] /b WORKDIR/run.scr
;;;;     Same GUI-exe + script mechanism as macOS/Linux — no COM. NB the
;;;;     Windows CLI takes /p and /b (AutoCAD-lineage), not the Unix -P/-B.
;;;;     /Automation is a BricsCAD executable switch that starts it with the
;;;;     main frame window HIDDEN (Bricsys Startup options doc); it combines
;;;;     with /B and does NOT mean ALFE's COM `--mode automation' backend —
;;;;     the direct /b file-protocol still drives the run. Windows only.
;;;;     $AUTOLISP_BRICSCAD_PROFILE names the profile; a CLEAN profile is
;;;;     required for pure-CAD runs, else the runner's default profile
;;;;     auto-loads a vertical app whose startup blocks the /b script.
;;;;
;;;;   Windows, automation mode (--mode automation, or :auto with no exe):
;;;;     cscript //nologo WORKDIR/bridge-bricscad.vbs
;;;;     The VBScript instantiates BricsCAD via COM, calls SendCommand
;;;;     with the run-common.lsp load. Kept as a fallback; the batch path
;;;;     avoids its SendCommand-timing and modal-dialog fragility.

(defpackage #:alfe.backend.bricscad
  (:use #:cl)
  (:import-from #:alfe.backend
                #:backend
                #:backend-name
                #:detect
                #:prepare-workdir
                #:start-engine
                #:eval-plan
                #:read-output
                #:send-input
                #:request-control
                #:shutdown
                #:cleanup-workdir
                #:session
                #:session-backend
                #:session-workdir
                #:session-dialect
                #:session-state
                #:session-request-timeout
                #:session-state-set
                #:register-backend)
  (:import-from #:alfe.error
                #:backend-not-available
                #:backend-bootstrap-error
                #:backend-eval-error)
  (:import-from #:alfe.workdir
                #:make-fresh-workdir
                #:remove-workdir)
  (:import-from #:alfe.backend.cad-common
                #:macos-p
                #:linux-p
                #:windows-p
                #:host-os
                #:env-binary
                #:first-existing
                #:windows-glob-existing-files
                #:vbs-escape
                #:applescript-escape
                #:cad-com-mode
                #:check-com-attach-pid
                #:expand-plugin-slots
                #:launcher-lines
                #:script-lines-scr-text
                #:refuse-script-lines-outside-batch
                #:call-launcher
                #:discover-runtime-lsp
                #:discover-bootstrap-lsp
                #:require-runtime-assets
                #:drive-protocol-actions
                ;; READY-wait launcher liveness. This package :USEs only CL,
                ;; so exporting these from cad-common is not enough — an
                ;; un-imported name reads as an internal
                ;; ALFE.BACKEND.BRICSCAD:: symbol and every launch dies with
                ;; an undefined-function error at RUNTIME (compile-time it is
                ;; a mere style warning).
                #:launcher-alive-or-clean-p
                #:launcher-failure-details
                #:launcher-state-description
                #:kill-engine-process
                #:cad-argument-path
                #:launcher-exit-code
                #:make-console-capture
                #:console-capture-launch-keys)
  (:import-from #:alfe.logging
                #:log-debug
                #:log-verbose
                #:log-info
                #:log-warn)
  (:export #:bricscad-backend
           #:make-bricscad-backend
           #:bricscad-backend-variant
           #:bricscad-backend-executable-path
           #:bricscad-backend-template-path
           #:bricscad-session
           #:emit-run-scr
           #:emit-bridge-vbs
           #:emit-launcher-applescript
           #:macos-app-bundle-for
           #:build-launch-argv
           #:discover-bricscad-binary
           #:discover-bricscad-template
           #:bundle-template-candidates
           #:cui-file-corrupt-p
           #:quarantine-corrupt-bricscad-cui))

(in-package #:alfe.backend.bricscad)

;;; --- backend class -------------------------------------------------

(defclass bricscad-backend (backend)
  ((variant
    :initarg :variant
    :reader bricscad-backend-variant
    :initform :auto
    :type (member :auto :batch :automation)
    :documentation
    "Launch mode. :auto picks :batch on macOS/Linux when a CLI binary
is found, otherwise :automation. The CLI's --mode flag is the
public switch.")
   (executable-path
    :initarg :executable-path
    :accessor bricscad-backend-executable-path
    :initform nil
    :documentation
    "Absolute path of the bricscad binary that DETECT discovered.")
   (template-path
    :initarg :template-path
    :accessor bricscad-backend-template-path
    :initform nil
    :documentation
    "Absolute path of the template .dwt/.dwg DETECT discovered (or
the user-overridden one via --dwg / $AUTOLISP_DWG).")
   (profile
    :initarg :profile
    :accessor bricscad-backend-profile
    :initform nil
    :documentation
    "Optional user-profile name, passed via /p (Windows) or -P (Unix).
Resolved from $AUTOLISP_BRICSCAD_PROFILE. A clean profile keeps a
pure-CAD run from auto-loading a vertical application."))
  (:default-initargs
   :name :bricscad
   :display-name "BricsCAD"))

(defun make-bricscad-backend (&key (variant :auto)
                                   executable-path
                                   template-path
                                   profile)
  (make-instance 'bricscad-backend
                 :variant variant
                 :executable-path executable-path
                 :template-path template-path
                 :profile profile))

;;; --- binary discovery -----------------------------------------------

(defun macos-bricscad-app-binary ()
  "On macOS, walk /Applications/BricsCAD* and return the first
.../Contents/MacOS/bricscad executable. Returns NIL if no
installation is found."
  (let ((apps (sort (directory "/Applications/BricsCAD*.app/")
                    #'string>
                    :key #'namestring)))
    (loop for app in apps
          for exe = (merge-pathnames "Contents/MacOS/bricscad" app)
          when (probe-file exe)
            do (return (namestring (truename exe))))))

(defun linux-bricscad-candidates ()
  "Linux candidates in priority order."
  (append
   (when (probe-file "/opt/bricsys/")
     (sort (mapcar #'namestring
                   (directory "/opt/bricsys/bricscad/V*/bricscad"))
           #'string>))
   (list "/opt/bricsys/bricscad/bricscad")))

(defun windows-bricscad-candidates ()
  "Windows candidates in priority order (descending version)."
  (sort (append
         (windows-glob-existing-files '("Bricsys/*/bricscad.exe"))
         ;; Keep the MSYS/MinGW-style /c fallback for compatibility
         ;; with Unix-like Windows runtimes that do expose that view.
         (mapcar #'namestring
                 (directory "/c/Program Files*/Bricsys/*/bricscad.exe")))
        #'string>))

(defun discover-bricscad-binary (&key
                                   (os (host-os)))
  "Run the platform-aware binary search documented in the issue.
Returns the absolute path of a usable bricscad executable, or NIL."
  (or (env-binary "BRICSCAD_EXE" :backend :bricscad)
      (cond
        ((eq os :macos)   (macos-bricscad-app-binary))
        ((eq os :linux)   (first-existing (linux-bricscad-candidates)))
        ((eq os :windows) (first-existing (windows-bricscad-candidates)))
        (t nil))))

(defun bundle-template-candidates (executable-path)
  "The templates shipped INSIDE a macOS BricsCAD bundle, best first.

BricsCAD keeps them at
  <bundle>/Contents/Resources/UserDataCache/Templates/<locale>/Default-m*.dwt
which the user-Library paths below do not cover: those name one locale
 (en_US) and one location, so a French install — where the templates are
=…/Templates/fr_FR/Default-m.dwt= — was invisible to discovery even
though the product ships a perfectly good blank drawing. The AutoCAD
backend has looked inside its own install (=UserDataCache/Template/…=)
all along; this is the same idea for the other vendor.

Ordering is deliberate rather than alphabetical:

- en_US first. A localised template carries localised layer and linetype
  names, and this drawing is the BASELINE of a vendor-divergence harness:
  anything the file contributes is noise in the measurement. Prefer the
  neutral one when the install has it, take what exists otherwise.
- =Default-mm.dwt= before =Default-m.dwt=, matching the existing
  preference below."
  (let ((bundle (and executable-path (macos-app-bundle-for executable-path))))
    (when bundle
      (let ((found (mapcar #'namestring
                           (directory
                            (merge-pathnames
                             "Contents/Resources/UserDataCache/Templates/*/Default-m*.dwt"
                             (uiop:ensure-directory-pathname bundle))))))
        (flet ((neutral-p (path) (and (search "/en_US/" path) t)))
          (sort found
                (lambda (a b)
                  (let ((na (neutral-p a))
                        (nb (neutral-p b)))
                    (cond ((and na (not nb)) t)
                          ((and nb (not na)) nil)
                          ;; "Default-mm.dwt" > "Default-m.dwt" under
                          ;; STRING>, which is the preference we want.
                          (t (string> a b)))))))))))

(defun discover-bricscad-template (&key requested executable-path workdir
                                        (allow-vendor-fallback t))
  "Resolve the drawing to launch BricsCAD with.

Order, and the reason for it:

  1. REQUESTED (--dwg), then $AUTOLISP_BRICSCAD_TEMPLATE, then
     $AUTOLISP_DWG. Anyone who names a drawing gets that drawing.
  2. A FRESH empty.dwg written into WORKDIR, from the copy carried in
     the image (alfe.drawing). This is the default.
  3. The vendor templates, and finally NIL (launch with no explicit
     drawing), as a safety net if (2) could not be written — unless
     ALLOW-VENDOR-FALLBACK is NIL, in which case this step is skipped
     and NIL is returned instead (see below for why a caller would ask
     for that).

Step 2 is new (issues/closed/empty-ressource.issue, pjb 2026-08-30) and it
replaces the previous default of pointing every run at ONE shared file.
Sharing produced MODAL DIALOGS -- \"in use by another instance\", \"open
read-only?\" -- when a previous CAD still held the lock or had modified
it, and a modal dialog in a batch launch is a hung run, not a slow one.
The workdir is unique per invocation and cleaned up after, so a drawing
written there is nobody else\'s.

This supersedes the argument that used to stand here against committing
a .dwg (\"a vendor binary bound to a format version\"). That objection is
real and is now recorded where the resource lives instead: a future
engine refusing AC1032 would refuse it LOUDLY, and the file is one to
replace rather than to maintain.

$AUTOLISP_BRICSCAD_TEMPLATE remains the zero-code answer when a machine
wants a specific blank drawing.

ALLOW-VENDOR-FALLBACK exists for DETECT (~below), which calls this with
no WORKDIR (none exists yet at backend-construction time, before any
per-invocation workdir has been created) purely to capture a genuine
EXPLICIT override (an env var) onto the backend for later inspection.
With the default T, that WORKDIR-less call would still fall through step
2 (which needs a workdir) straight to step 3, caching a VENDOR template
as if it were something the user asked for — and every later per-
invocation caller that checks the cached value first (as callers
legitimately should, so a real override wins) would then never reach
its OWN, correctly workdir-aware call to this same function, silently
defeating step 2's whole point for exactly the callers most likely to
need it. Found live, 2026-09-12, alfe-bricscad-automation-macos-reopens-
welcome-page: automation mode keeps BricsCAD running across invocations,
so a killed run leaves a stale .dwl lock on that SAME cached, shared
vendor file, and every subsequent run hits the modal dialog step 2 exists
to avoid. DETECT passing NIL here is what keeps its cached value honestly
NIL unless the user actually asked for something."
  (or (and requested
           (probe-file requested)
           (namestring (truename requested)))
      (env-binary "AUTOLISP_BRICSCAD_TEMPLATE")
      (env-binary "AUTOLISP_DWG")
      (and workdir
           (let ((fresh (alfe.drawing:fresh-empty-dwg workdir)))
             (and fresh (namestring fresh))))
      (and allow-vendor-fallback
           (or (first-existing
                (mapcar (lambda (p) (uiop:native-namestring p))
                        (list "~/Library/Application Support/Bricsys/BricsCAD/V26x64/en_US/Templates/Default-mm.dwt"
                              "~/Library/Application Support/Bricsys/BricsCAD/V26x64/en_US/Templates/Default-m.dwt"
                              "/Library/Application Support/Bricsys/BricsCAD/V26x64/Templates/Default-mm.dwt")))
               (first-existing (bundle-template-candidates executable-path))))))

(defun discover-bricscad-profile ()
  "Resolve the BricsCAD user profile to launch with (the /p or -P switch).
Named by $AUTOLISP_BRICSCAD_PROFILE (or $BRICSCAD_PROFILE); NIL means
launch with the default/last-used profile.

This matters because on this runner the DEFAULT profile has the EPURE /
SCHMS+ vertical application loaded (its ribbon shows even for a bare
bricscad.exe), and that on-startup app-load blocks the /b script. A
pure-CAD run must therefore name a CLEAN profile explicitly (e.g. the
unnamed \"<<Profil sans nom>>\") rather than trust the default."
  (let ((p (or (uiop:getenv "AUTOLISP_BRICSCAD_PROFILE")
               (uiop:getenv "BRICSCAD_PROFILE"))))
    (if (and p (plusp (length p))) p nil)))

;;; --- DETECT --------------------------------------------------------

(defmethod detect ((backend bricscad-backend) &key)
  (let ((binary (discover-bricscad-binary)))
    ;; Automation mode on macOS/Windows can sometimes proceed without
    ;; a CLI binary (the OS bridge handles launching), but for V1 we
    ;; require the binary so DETECT has a concrete artefact to surface.
    (unless binary
      (error 'backend-not-available
             :backend :bricscad
             :code :no-binary
             :message
             "BricsCAD binary not found. Set $BRICSCAD_EXE or install BricsCAD."
             :details
             (list :probed
                   (list (uiop:getenv "BRICSCAD_EXE")
                         (cond ((macos-p)   "/Applications/BricsCAD*.app")
                               ((linux-p)   "/opt/bricsys/bricscad/V*/bricscad")
                               ((windows-p) "/c/Program Files*/Bricsys/*/bricscad.exe"))))))
    (setf (bricscad-backend-executable-path backend) binary
          ;; ALLOW-VENDOR-FALLBACK NIL: DETECT runs before any
          ;; per-invocation workdir exists, so it can never reach step 2
          ;; (the fresh, safe-to-reuse empty.dwg) — without this, it
          ;; would silently fall through to step 3 (a SHARED vendor
          ;; template) and cache that as if the user had asked for it,
          ;; permanently shadowing every later per-invocation caller's
          ;; own, correctly workdir-aware discovery. See
          ;; DISCOVER-BRICSCAD-TEMPLATE's docstring for the full story
          ;; (alfe-bricscad-automation-macos-reopens-welcome-page,
          ;; 2026-09-12). This keeps the cached value honestly NIL unless
          ;; the user actually asked for something explicit ($AUTOLISP_
          ;; BRICSCAD_TEMPLATE / $AUTOLISP_DWG), which every later caller
          ;; still correctly prefers over its own fresh discovery.
          (bricscad-backend-template-path backend)
          (discover-bricscad-template :executable-path binary
                                       :allow-vendor-fallback nil)
          (bricscad-backend-profile backend)
          (discover-bricscad-profile))
    backend))

;;; --- emitter: run.scr (batch mode) --------------------------------

(defun runtime-trust-entry (runtime-load-path)
  "The TRUSTEDPATHS entry approving the directory of RUNTIME-LOAD-PATH and
its subdirectories: forward slashes, no trailing separator, then `/...',
the form the COM bridge appends (*com-runtime-trust-vbs*)."
  (let ((directory (uiop:native-namestring
                    (uiop:pathname-directory-pathname
                     (truename runtime-load-path)))))
    (concatenate 'string
                 (string-right-trim "/" (substitute #\/ #\\ directory))
                 "/...")))

(defun bricscad-major-version (executable)
  "The major version of the BricsCAD EXECUTABLE, read from its install
directory (=.../BricsCAD V27 fr_FR/bricscad.exe= -> 27), or NIL. A string
is searched as is: NAMESTRING would parse it, and CCL reads the drive of
=C:/...= as a logical host."
  (let* ((path (typecase executable
                 (string executable)
                 (pathname (namestring executable))))
         (at (and path (search "BricsCAD V" path :test #'char-equal))))
    (when at
      (parse-integer path :start (+ at (length "BricsCAD V")) :junk-allowed t))))

(defun script-quit-leaves-bricscad-running-p (executable)
  "True for the BricsCAD whose QUIT, run from its startup script (/b), closes
its window but never ends its process: V27 on MS-Windows (alfe 2.4.62,
alfe-bricscad-v27-quit-timeout; neither WM_QUIT nor time ends it then). Its
run.scr leaves QUIT out, and alfe closes its window after the session
(SHUTDOWN-CAD-SESSION :FRAME-CLASS), which ends it with exit code 0."
  (let ((major (bricscad-major-version executable)))
    (and (windows-p) major (>= major 27))))

(defun emit-run-scr (workdir runtime-load-path
                     &key (quit-on-finish-p t) (quit-line-p t) script-lines)
  "Write WORKDIR/run.scr — the SCR script BricsCAD runs in batch
(-B) mode. The script loads run-common.lsp (which itself loads the
autolisp-remote-io runtime) and, when QUIT-ON-FINISH-P is true,
closes the active document without saving and quits without saving
(._QUIT _N): alfe's shutdown never saves a drawing; a script that wants its
drawing saved saves it itself (alfe-cad-lifecycle-rules, pjb 2026-11-09).
QUIT-LINE-P false leaves the QUIT itself out -- the drawing is still closed --
for a BricsCAD that its script's QUIT would leave running
(SCRIPT-QUIT-LEAVES-BRICSCAD-RUNNING-P): alfe closes its window instead.
SECURELOAD is never touched (alfe-bricscad-bootstrap-secureload-zero): like
the COM bridge, run.scr approves only the invocation's runtime directory by
appending WORKDIR/... to TRUSTEDPATHS, and puts TRUSTEDPATHS back once the
session ends, while BricsCAD still runs -- only when it changed it.

Returns the path of the emitted file."
  (let* ((path (merge-pathnames "run.scr" workdir))
         (marker (namestring (merge-pathnames "run-scr-started.txt" workdir)))
         (raw (with-output-to-string (out)
                 ;; Prove the script actually ran: drop a marker file as the
                 ;; very first action. If run-scr-started.txt exists in a kept
                 ;; workdir but debug.log is empty, the (load) is the problem;
                 ;; if the marker is ALSO absent, the -B/​/b script switch never
                 ;; fired the script at all.
                 (format out "(setq alfe-scr-mark (open ~S \"w\"))~%" marker)
                 (format out "(if alfe-scr-mark (progn (write-line \"run.scr executing\" alfe-scr-mark) (close alfe-scr-mark)))~%")
                 ;; Trust the runtime directory before the load: the runtime
                 ;; lives in a temp workdir, which SECURELOAD>0 would
                 ;; otherwise block with a modal "load unsigned file?"
                 ;; dialog. SECURELOAD itself stays as the user set it
                 ;; (alfe-bricscad-bootstrap-secureload-zero); only this
                 ;; directory (and below) is approved, through TRUSTEDPATHS,
                 ;; as the COM bridge does. TRUSTEDPATHS may be read-only
                 ;; (admin-configured BricsCAD V26): the SETVAR is caught, a
                 ;; refusal leaves the load to SECURELOAD, and nothing is
                 ;; restored then.
                 (format out "(setq alfe--trust-entry ~S)~%"
                         (runtime-trust-entry runtime-load-path))
                 (format out "(setq alfe--old-trustedpaths (getvar \"TRUSTEDPATHS\"))~%")
                 (format out "(setq alfe--trust-changed (if (and alfe--old-trustedpaths (not (vl-string-search (strcase alfe--trust-entry) (strcase alfe--old-trustedpaths)))) (not (vl-catch-all-error-p (vl-catch-all-apply 'setvar (list \"TRUSTEDPATHS\" (if (= alfe--old-trustedpaths \"\") alfe--trust-entry (strcat alfe--old-trustedpaths \";\" alfe--trust-entry))))))))~%")
                 ;; Plug-in lines (hook :launcher-lines): EPURE runs its
                 ;; control script here, before alfe's runtime is loaded.
                 (dolist (line (launcher-lines :before-load :scr :batch))
                   (write-line line out))
                 (format out "(load ~S)~%"
                         (namestring (truename runtime-load-path)))
                 ;; The session has ended: put TRUSTEDPATHS back as it was.
                 (format out "(if alfe--trust-changed (vl-catch-all-apply 'setvar (list \"TRUSTEDPATHS\" alfe--old-trustedpaths)))~%")
                 ;; The load only returns when the session ends, so these
                 ;; run after it, before the final _QUIT.
                 (dolist (line (launcher-lines :after-load :scr :batch))
                   (write-line line out))
                 ;; --script-line: at the CAD's top level, the session over
                 (let ((text (script-lines-scr-text workdir script-lines)))
                   (when text (write-string text out)))
                 (when quit-on-finish-p
                   ;; The trailing space-then-newline on FILEDIA is
                   ;; intentional — BricsCAD's SCR parser treats the
                   ;; newline as the command terminator.
                   (format out "._FILEDIA 0~%")
                   ;; QUIT can open a GUI save dialog even with a Lisp answer.
                   ;; Close the owned batch document explicitly first.
                   (format out "(vl-load-com)~%(vla-close (vla-get-ActiveDocument (vlax-get-acad-object)) :vlax-false)~%")
                   (when quit-line-p
                     (format out "._QUIT _N~%")))))
         (text (alfe.plugin:run-hook :launcher-script raw
                                     :kind :scr :variant :batch :path path)))
    (with-open-file (out path :direction :output
                              :if-exists :supersede
                              :if-does-not-exist :create
                              :external-format :utf-8)
      (write-string text out))
    path))

;;; --- emitter: bridge-bricscad.vbs (Windows automation) ------------

(defparameter *bridge-bricscad-vbs-template*
  ;; A VBScript comment is an apostrophe (or REM), NEVER `;;' — see the
  ;; note on the AutoCAD template. Same defect, same file position: it is
  ;; a syntax error at line 1. Kept ASCII because cscript reads a .vbs as
  ;; ANSI unless it carries a BOM, and this one is written UTF-8 without.
  "' BricsCAD COM bridge - emitted by alfe.backend.bricscad
' The placeholders ${RUNLSPFILE}, ${STATUSFILE}, ${ERRFILE},
' ${COMMODE}, ${DEBUGFILE} are substituted by EMIT-BRIDGE-VBS.

Option Explicit
Dim lifeWasVisible
${READY_BUDGET}
Dim fso, app, doc, runFile, statusFile, errFile, commode, debugFile
Dim attached, created, rc

Set fso = CreateObject(\"Scripting.FileSystemObject\")
Dim dwgFile
dwgFile = \"${DWGFILE}\"
runFile     = \"${RUNLSPFILE}\"
statusFile  = \"${STATUSFILE}\"
errFile     = \"${ERRFILE}\"
commode     = \"${COMMODE}\"
debugFile   = \"${DEBUGFILE}\"

Sub AppendLine(path, text)
  Dim f
  Set f = fso.OpenTextFile(path, 8, True)
  f.WriteLine text
  f.Close
End Sub

Sub VBSDebug(msg)
  If debugFile <> \"\" Then AppendLine debugFile, \"[VBS] \" & msg
End Sub

Sub EmitFlags(att, cre)
  Dim a, c
  If att Then a = \"1\" Else a = \"0\"
  If cre Then c = \"1\" Else c = \"0\"
  WScript.StdOut.WriteLine \"ATTACHED=\" & a
  WScript.StdOut.WriteLine \"CREATED=\"  & c
End Sub

attached = False
created  = False
' app/doc MUST be object references before any `Is Nothing` test: an
' unassigned Dim variable is Empty, and `Empty Is Nothing` raises the
' runtime error 424 \"Object required\". A failed GetObject leaves app
' unassigned, so without this the attach-miss path dies at `If app Is
' Nothing` instead of falling through to CreateObject.
Set app = Nothing
Set doc = Nothing

VBSDebug \"bridge start; commode=\" & commode

If commode = \"attach\" Or commode = \"auto\" Then
  On Error Resume Next
  Set app = GetObject(, \"BricscadApp.AcadApplication\")
  If Err.Number = 0 And Not (app Is Nothing) Then attached = True
  VBSDebug \"GetObject attach: Err=\" & Err.Number & \" attached=\" & attached
  Err.Clear
  On Error GoTo 0
End If

If app Is Nothing Then
  If commode = \"attach\" Then
    AppendLine errFile, \"ERROR COM bridge: no running BricsCAD to attach to.\"
    EmitFlags False, False
    WScript.Quit 4
  End If
  ' The selected BricsCAD's own ProgID (BricscadApp.AcadApplication.27.0):
  ' the unversioned one starts whichever version registered last (its
  ' CurVer), whatever --cad chose. Not registered: the unversioned one.
  VBSDebug \"CreateObject ${PROGID} ...\"
  On Error Resume Next
  Set app = CreateObject(\"${PROGID}\")
  If Err.Number <> 0 And \"${PROGID}\" <> \"BricscadApp.AcadApplication\" Then
    AppendLine errFile, \"WARNING COM bridge: ${PROGID} is not registered (\" & Err.Description & \"); starting the BricsCAD registered as BricscadApp.AcadApplication\"
    Err.Clear
    Set app = CreateObject(\"BricscadApp.AcadApplication\")
  End If
  If Err.Number <> 0 Then
    AppendLine errFile, \"ERROR COM bridge: could not launch BricsCAD: \" & Err.Description
    VBSDebug \"CreateObject FAILED: \" & Err.Description & \"; quit 4\"
    EmitFlags False, False
    WScript.Quit 4
  End If
  Err.Clear
  On Error GoTo 0
  created = True
  VBSDebug \"CreateObject ok\"
End If

On Error Resume Next
lifeWasVisible = app.Visible
Err.Clear
On Error GoTo 0
app.Visible = True
EmitFlags attached, created

${PLUGIN_AFTER_APP}
On Error Resume Next
VBSDebug \"app.Name=\" & app.Name & \" ver=\" & app.Version & \" docs=\" & app.Documents.Count
Err.Clear
On Error GoTo 0

Dim docReady, docAttempt, docError
docReady = False
Set doc = Nothing
For docAttempt = 1 To 20
  If docAttempt > 1 And Not BudgetLeft() Then Exit For
  On Error Resume Next
  If dwgFile <> \"\" Then
    If doc Is Nothing Then Set doc = app.Documents.Open(dwgFile)
    If Not (doc Is Nothing) Then doc.Activate
  Else
    If app.Documents.Count = 0 Then Call app.Documents.Add(\"\")
    Set doc = app.ActiveDocument
  End If
  If Err.Number = 0 And Not (doc Is Nothing) Then
    docReady = True
    On Error GoTo 0
    Exit For
  End If
  docError = Err.Number & \" \" & Err.Description
  Err.Clear
  On Error GoTo 0
  WScript.Sleep 1000
Next
If Not docReady Then
  AppendLine errFile, \"ERROR COM bridge: cannot open requested drawing: \" & dwgFile & \" (\" & docError & \")\"
  If created Then
    On Error Resume Next
    app.Quit
    On Error GoTo 0
  End If
  WScript.Quit 4
End If

' Give a freshly-created BricsCAD a moment to finish initialising its
' document/command context before pushing a command at it; a SendCommand
' issued too early can be silently dropped.
If created Then WScript.Sleep 3000

${PLUGIN_AFTER_DOCUMENT}
${PLUGIN_BEFORE_LOAD}
Dim cmd
cmd = \"(load \"\"\" & Replace(runFile, \"\\\", \"/\") & \"\"\") \"
VBSDebug \"SendCommand load: \" & cmd
On Error Resume Next
Call doc.SendCommand(cmd)
If Err.Number <> 0 Then
  AppendLine errFile, \"ERROR COM bridge: SendCommand failed: \" & Err.Description
  VBSDebug \"SendCommand load FAILED: \" & Err.Description & \"; quit 4\"
  WScript.Quit 4
End If
On Error GoTo 0
VBSDebug \"load dispatched; handing off to alfe poller; quit 0\"

' The runtime publishes its own status; the VBS exits as soon as it
' has dispatched the load. The alfe-side poller takes over.
WScript.Quit 0
"
  "VBScript template for the Windows COM bridge. Placeholders are
substituted by EMIT-BRIDGE-VBS at emit time.")

(defun substitute-placeholders (template alist &key (escape #'vbs-escape))
  "Substitute every ${KEY} occurrence in TEMPLATE with the matching
value from ALIST. Cheap one-pass replacement; placeholders that
don't appear in ALIST are left as-is so the caller can spot
unfilled slots in tests.

ESCAPE is applied to each value on the way in. It defaults to
VBS-ESCAPE because the first template here was the VBScript bridge,
where a literal quote must be doubled. Callers whose template is NOT
VBScript must pass their own (or #'IDENTITY and escape at the call
site): the AppleScript launcher injects a code fragment as well as
string literals, and doubling the quotes in
`do shell script \"open -a \" & quoted form of appPath'
turned it into the un-runnable `do shell script \"\"open -a \"\" & ...'."
  (let ((out template))
    (loop for (key . value) in alist
          do (setf out (uiop:frob-substrings
                        out (list (format nil "${~A}" key))
                        (funcall escape value))))
    out))

(defun bricscad-com-progid (executable-path)
  "The COM ProgID that starts the BricsCAD at EXECUTABLE-PATH: versioned
(BricscadApp.AcadApplication.27.0) when its major version is known -- the
unversioned ProgID starts whichever version registered last (measured on a
host with V25 and V27: CurVer 25.0) -- else the unversioned one. Two
languages of one version share it."
  (let ((major (and executable-path
                    (ignore-errors (bricscad-major-version executable-path)))))
    (if (integerp major)
        (format nil "BricscadApp.AcadApplication.~D.0" major)
        "BricscadApp.AcadApplication")))

(defun emit-bridge-vbs (path
                        &key runtime-load-path
                             drawing-path
                             status-path
                             error-path
                             debug-path
                             (com-mode "launch")
                             (progid "BricscadApp.AcadApplication")
                             (ready-secs 300))
  "Write the BricsCAD VBScript bridge to PATH, with placeholders
substituted from the provided session paths. READY-SECS is alfe's READY
timeout: the bridge's own waits end 10 s before it."
  (let ((text (alfe.plugin:run-hook
               :launcher-script
               ;; The plug-in slots are filled AFTER the placeholders: their
               ;; lines are VBScript already and must not be quote-doubled.
               (expand-plugin-slots
                (substitute-placeholders
                 (alfe.backend.cad-common::instrument-owned-com-bridge
                  *bridge-bricscad-vbs-template* path
                  :trust-runtime-p t)
                 `(("DWGFILE" . ,(etypecase drawing-path (string drawing-path) (pathname (uiop:native-namestring drawing-path)) (null "")))
                   ("RUNLSPFILE"  . ,(namestring runtime-load-path))
                   ("STATUSFILE"  . ,(namestring status-path))
                   ("ERRFILE"     . ,(namestring error-path))
                   ("ALFE_PID"    . ,(format nil "~D" (or (ignore-errors (alfe.workdir::current-pid)) 0)))
                   ("READY_SECS"  . ,(format nil "~D" (max 1 (- (ceiling ready-secs) 10))))
                   ("COMMODE"     . ,com-mode)
                   ("PROGID"      . ,progid)
                   ("DEBUGFILE"   . ,(if debug-path (namestring debug-path) ""))))
                :automation)
               :kind :vbs :variant :automation :path path)))
    (with-open-file (out path :direction :output
                              :if-exists :supersede
                              :if-does-not-exist :create
                              :external-format :utf-8)
      (write-string text out))
    path))

;;; --- emitter: launcher.applescript (macOS automation) ------------

(defparameter *bricscad-applescript-template*
  "-- BricsCAD macOS automation launcher — emitted by alfe.backend.bricscad
--
-- Types `(load \"<run-common.lsp>\")' into BricsCAD's command line with
-- synthetic keystrokes. That needs BOTH an interactive GUI session AND
-- Accessibility (TCC) permission for whatever process runs osascript; without
-- either, System Events raises an error and osascript exits non-zero. alfe
-- surfaces that exit code and stderr now instead of waiting out the READY
-- timeout (alfe-bricscad-automation-macos).

global cadPid, exePath
set runLspFile to \"${RUNLSPFILE}\"
set appPath to \"${APPPATH}\"
set docPath to \"${DOCPATH}\"
set exePath to \"${EXEPATH}\"
set cadPid to 0

-- WHICH BricsCAD (alfe-cad-launch-new-by-default, 2026-10-23). Several may
-- run under the same process name -- this run's, an earlier run's, a
-- person's -- so every step below addresses ONE process by its unix id,
-- cadPid, which LAUNCHCOMMAND settles: the instance it STARTED (the
-- default, `open -n'), the one `open -a' brings forward (--backend
-- attach), or the one named (--attach-pid). Measured by probe
-- cad-instances on BricsCAD V26 macOS: a second launch is a second live
-- process, and System Events makes any one of several same-named
-- processes frontmost by unix id.
on cadPids()
  try
    return paragraphs of (do shell script \"pgrep -U $(id -u) -f \" & quoted form of exePath)
  on error
    return {}
  end try
end cadPids

on cadProcess()
  tell application \"System Events\" to return first application process whose unix id is cadPid
end cadProcess

-- Launch (or attach), and settle cadPid. `open -a' alone is idempotent: it
-- activates an already-running copy rather than starting a second one --
-- which is why a LAUNCH uses `open -n -a'.
--
-- The previous template did probe, and was wrong twice over: it wrote
-- `set running to exists (processes whose name is \"bricscad\")', but
-- `running' is a RESERVED AppleScript property term, and it then addressed
-- the app as `application \"BricsCAD\"' while the installed bundle is named
-- e.g. \"BricsCAD V26.app\". Either fault aborts the script before a single
-- keystroke is sent — which is exactly what the first macOS probe run saw:
-- status.txt stuck at BOOTING with empty stdout/stderr.
${LAUNCHCOMMAND}

-- Wait for BricsCAD to actually OWN THE KEYBOARD before typing, instead of
-- guessing with a fixed delay. `keystroke' has no target: it goes to whatever
-- is frontmost at that instant. If BricsCAD is still starting, the text lands
-- in the terminal that ran osascript and is silently lost — the script still
-- exits 0, so from alfe's side it looks exactly like success while status.txt
-- stays at BOOTING forever. That is what the 2026-08-01 macOS probe hit: a
-- clean run (Accessibility granted, `UI elements enabled' -> true, exit 0)
-- whose keystrokes never reached the CAD.
--
-- AppleScript's `contains' is case-insensitive, so this matches the process
-- whatever the bundle calls itself (\"BricsCAD\", \"bricscad\", \"BricsCAD V26\").
set frontApp to \"\"
set frontPid to 0
set focused to false
repeat ${STARTUPWAIT} times
  try
    tell application \"System Events\"
      set frontmost of (my cadProcess()) to true
      set frontProc to first application process whose frontmost is true
      set frontApp to name of frontProc
      set frontPid to unix id of frontProc
    end tell
    if frontPid = cadPid then
      set focused to true
      exit repeat
    end if
  end try
  delay 1
end repeat

-- Record what actually had focus, so a failure says where the keystrokes went
-- rather than leaving us to guess.
try
  do shell script \"printf '%s\\\\n' \" & quoted form of (\"frontmost=\" & frontApp & \" pid=\" & frontPid & \" target=\" & cadPid & \" focused=\" & (focused as text)) & \" > \" & quoted form of \"${FOCUSLOG}\"
end try

if not focused then
  -- Do NOT type into someone else's window. Exiting non-zero makes alfe abort
  -- the READY wait at once (LAUNCHER-FAILED) and report this message, instead
  -- of spending the whole timeout on a run that cannot succeed.
  error \"BricsCAD (process \" & cadPid & \") never became frontmost within ${STARTUPWAIT}s (frontmost was \\\"\" & frontApp & \"\\\", process \" & frontPid & \"); refusing to send keystrokes to another application.\" number 1
end if

-- \"BricsCAD is the frontmost PROCESS\" (just confirmed) says nothing
-- about whether a just-opened DOCUMENT has finished initializing — the
-- process can become frontmost well before its UI (ribbon, console
-- panel) has settled. Found live (2026-09-12): sending F2 to reveal a
-- closed console panel immediately after LAUNCHCOMMAND opened a fresh
-- document could fire before BricsCAD was ready to act on it, leaving
-- the console still closed even though the SAME F2 keystroke worked
-- correctly moments later run by hand. A short fixed settle delay here
-- is a pragmatic bound, not a proof of readiness — genuine polling for
-- document-readiness is a further refinement, not attempted this round.
delay 1.5

-- On a genuinely COLD launch this installation can show a STACK of
-- startup dialogs before any document/console is usable at all —
-- confirmed live (2026-09-12): a \"BricsCAD Launcher\" workspace-selection
-- dialog first, then (specific to a template left locked by a PREVIOUS
-- automation run that was killed abnormally while it had that template
-- open — a realistic recovery scenario, not just a testing artefact) a
-- \"Fichier de verrouillage Dwl trouvé\" (lock-file-found) dialog right
-- after it. Neither is reachable by FINDCONSOLEWINDOW's own logic (both
-- are correctly EXCLUDED from matching by name, since their titles do
-- not contain \"bricscad\" the same way the real console's does not —
-- they just never get treated as A console either), and the
-- frontmost-wait loop above only confirms BRICSCAD ITSELF is frontmost —
-- a dialog IS part of that same process, so the wait succeeds while a
-- dialog still blocks everything underneath it.
--
-- Return reliably dismisses BOTH dialog types via whichever button is
-- their own default/highlighted one, verified live, WITHOUT hard-coding
-- either dialog's locale-specific button label (\"Lancer BricsCAD\",
-- \"OK\"). Sending it here, bounded and only after the frontmost-wait
-- above already confirmed BricsCAD is frontmost, is safe: if no dialog
-- is actually present it lands on whatever BricsCAD's own console/prompt
-- already has focus, which is a harmless no-op there (an empty Return at
-- an idle prompt), not on some unrelated foreground application.
on dismissStartupDialogs(procName)
  repeat 5 times
    if my findConsoleWindow(procName) is not missing value then return
    try
      tell application \"System Events\" to key code 36 -- Return
    end try
    delay 0.6
  end repeat
end dismissStartupDialogs

my dismissStartupDialogs(\"bricscad\")

-- ------------------------------------------------------------------
-- Window-targeted, deviation-aware injection (alfe-bricscad-automation-
-- macos-osascript, 2026-09-11 live BricsCAD V26/macOS session).
--
-- \"BricsCAD is frontmost\" (just checked above) is NECESSARY but NOT
-- SUFFICIENT: BricsCAD Lite runs its command console as a window
-- SEPARATE from the drawing window, and the app can be frontmost while
-- the DRAWING window — not the console — holds actual keyboard focus.
-- That silently swallowed every keystroke in all five earlier CI
-- rounds, which only ever checked the app-level frontmost name.
--
-- Empirically, the console window is the one whose AXMain attribute is
-- true; every other BricsCAD window (the drawing window, tooltips,
-- palettes) reports AXMain = false. This is locale-independent — do
-- NOT match by window title/name (it is translated, e.g. \"Historique
-- des invites\" in French, \"Prompt History\" in English).
--
-- The console exposes NO accessible text value (no AXTextField /
-- AXTextArea anywhere in its tree — it is one custom-painted widget
-- combining scrollback and the live input line), so there is no way to
-- read back how much of an injected string actually landed. That is
-- why the retry logic below always discards and retypes the WHOLE
-- command on a deviation rather than attempting a character-level
-- resume: a resume would require reading state that provably does not
-- exist here.

on findConsoleWindow(procName)
  -- NOT matched by AXMain: found live (2026-09-12) that AXMain migrates
  -- to whichever window last held real OS focus, INCLUDING the drawing
  -- window (e.g. right after opening a document via `open -a app
  -- docPath') — the very first live investigation of this template
  -- happened to catch AXMain on the console and that was mistakenly
  -- generalized as a stable identifier. It was true then, not always.
  --
  -- NOT matched by subrole either: both the console and the drawing
  -- window report AXStandardWindow.
  --
  -- Matched instead by EXCLUSION: the drawing window's title is the
  -- PRODUCT name (\"BricsCAD Lite\" on this install) and stays that way
  -- regardless of which document/tab is open — confirmed live across
  -- many different open documents this session. \"BricsCAD\" is a brand
  -- name and does not get translated by locale, so a window whose name
  -- does NOT contain it, has a real (non-empty) name, and is a standard
  -- window is the console, in any language, without hard-coding any of
  -- its translated titles (\"Historique des invites\" in French,
  -- \"Prompt History\" in English, etc.).
  --
  -- Outer `try' added alongside the per-window one already here: a
  -- transient System Events hiccup enumerating `windows' itself (same
  -- class documented on TYPEWATCHINGFOCUS) must degrade to \"not found
  -- this attempt\" — handled by the caller's normal retry path — rather
  -- than crash the whole script uncaught.
  try
    tell application \"System Events\"
      tell (my cadProcess())
        repeat with w in windows
          try
            set wName to name of w
            set wSubrole to subrole of w
            if wSubrole is \"AXStandardWindow\" and wName is not missing value and (length of wName) > 0 and wName does not contain \"bricscad\" then
              return w
            end if
          end try
        end repeat
      end tell
    end tell
  end try
  return missing value
end findConsoleWindow

on clampNumber(v, lo, hi)
  if v < lo then
    return lo
  else if v > hi then
    return hi
  else
    return v
  end if
end clampNumber

-- Click well inside the console window (never on its scrollbar or title
-- bar) to give THAT WINDOW keyboard focus, as distinct from merely
-- activating the app. Verified empirically: the app being frontmost
-- alone was not enough, but a click at a point like this followed by
-- `keystroke' delivered text that BricsCAD actually typed and evaluated.
on focusConsoleWindow(cmdWin)
  -- Property access on a UI-element reference returned out of a `tell'
  -- block must itself be re-wrapped in the matching `tell application' —
  -- the reference does not resolve on its own outside that context (macOS
  -- error -1700, found by actually running this against live BricsCAD).
  --
  -- The whole body is inside a `try': a transient System Events hiccup
  -- here (same class as the one documented on TYPEWATCHINGFOCUS) must not
  -- crash the script uncaught. This handler has no return value the
  -- caller checks, so swallowing is correct — a click that silently
  -- failed to register is exactly the kind of misalignment
  -- CONSOLESTILLFOCUSED / VERIFYTYPEDLINE are there to catch downstream,
  -- which is a cleaner single place to react to it than duplicating that
  -- logic here.
  try
    tell application \"System Events\"
      set wPos to position of cmdWin
      set wSize to size of cmdWin
    end tell
    -- Click NEAR THE TOP of the window, not the bottom, then use Cmd+End
    -- (a standard Cocoa text-editing shortcut, moveToEndOfDocument: — NOT
    -- the same as the Cmd+E isoplane mixup from earlier in this
    -- investigation) to move the caret to the true end of the buffer
    -- regardless of where the click landed.
    --
    -- Any offset measured from the window's BOTTOM (a fixed pixel amount,
    -- or even a fraction of the window's own height) is fragile: found
    -- live (2026-09-12) that this console can end up positioned low
    -- enough on screen that its lower portion sits UNDER the macOS Dock —
    -- a click there hits the Dock instead of the console, and nothing
    -- lands at all, with no error to signal it (the Dock silently eats
    -- the click). The window's TOP, by contrast, is never obscured by
    -- the Dock regardless of how the window is positioned, so clicking
    -- there is unconditionally safe — and Cmd+End then reaches the live
    -- prompt from wherever the click actually put the caret, verified
    -- live: typing after click-top + Cmd+End landed correctly at the
    -- bottom prompt even though that exact screen region was itself
    -- under the Dock and not fully visible in a screenshot — the
    -- keyboard-level delivery is unaffected by the Dock, only mouse
    -- clicks are.
    set clickX to (item 1 of wPos) + my clampNumber(400, 40, (item 1 of wSize) - 40)
    set clickY to (item 2 of wPos) + my clampNumber(30, 20, (item 2 of wSize) - 15)
    tell application \"System Events\" to click at {clickX, clickY}
    -- A delay HERE, not just a shared one at the caller, matters: found
    -- live (2026-09-12) that sending Cmd+End in the SAME `tell' block
    -- immediately after the click (no gap at all) could race ahead of
    -- the click's own focus-transfer actually completing, silently
    -- landing nowhere. The caller's own post-call delay is not a
    -- substitute — it runs after BOTH of these, not between them.
    delay 0.2
    tell application \"System Events\" to key code 119 using command down -- Cmd+End
  end try
end focusConsoleWindow

-- Guarantee an EMPTY prompt before typing anything, regardless of what
-- (if anything) was already sitting there. Found necessary by actually
-- running this against live BricsCAD (2026-09-11): the console is a real
-- position-aware text field, not an append-only terminal — a click can
-- land MID-STRING if something uncommitted is already present (e.g. a
-- leftover fragment from an earlier interrupted script), and typing then
-- INSERTS there instead of appending, corrupting both the old and the
-- new text together.
--
-- NOT implemented as Shift+Home + one Backspace, even though that reads
-- as the obvious way to delete a selection: found live (2026-09-12) that
-- Backspace here deletes exactly ONE character regardless of an active
-- selection's extent — the selection itself is real and correctly
-- respected by Cmd+C (VERIFYTYPEDLINE's read-back has always worked),
-- just not by Backspace. A single-Backspace clear reliably left the
-- LAST character of whatever was there behind, which then prefixed
-- itself onto the next typed command (observed: leftover \"AB\" ->
-- Shift+Home+one Backspace -> \"A\" survives -> typing \"(load ...\"
-- next produced the submitted, malformed \"A(load\"). Cmd+End (so the
-- selection, and this loop, start from the true end regardless of where
-- a prior click landed) followed by a BOUNDED loop of plain Backspaces
-- is empirically reliable instead — verified live clearing exactly this
-- kind of leftover. 250 is comfortably above any realistic command
-- length for this use (a `(load \"<path>\")' form).
on clearConsoleLine(procName)
  -- Swallowed for the same reason as FOCUSCONSOLEWINDOW: no checked
  -- return value, and a failure here manifests downstream as a
  -- VERIFYTYPEDLINE mismatch anyway, which already has its own recovery
  -- path.
  try
    tell application \"System Events\" to key code 119 using command down -- Cmd+End
    delay 0.1
    tell application \"System Events\"
      repeat 250 times
        key code 51 -- Backspace
      end repeat
    end tell
  end try
end clearConsoleLine

-- Is the console window BOTH (a) in the frontmost PROCESS and (b) the
-- FOCUSED window within that process? (a) alone is not enough: BricsCAD
-- Lite has (at least) two windows, and the process staying frontmost
-- while the DRAWING window silently takes over key-window status inside
-- it — a click on the drawing area, an internal tooltip/autosave prompt,
-- anything — is invisible to a process-level check alone. AXFocusedWindow
-- is the process-relative primitive for \"which of MY OWN windows has
-- the keyboard right now\" (verified live, 2026-09-11:
-- `tell process \"bricscad\" to get value of attribute \"AXFocusedWindow\"'
-- correctly reports the console window while it holds focus). Wrapped in
-- `try' because a fully backgrounded process can raise resolving its own
-- attributes; any error there means \"cannot confirm focus\", i.e. false.
on consoleStillFocused(procName)
  set ok to false
  try
    tell application \"System Events\"
      if (unix id of first process whose frontmost is true) = cadPid then
        if (value of attribute \"AXMain\" of (value of attribute \"AXFocusedWindow\" of (my cadProcess()))) then
          set ok to true
        end if
      end if
    end tell
  end try
  return ok
end consoleStillFocused

-- Type TXT in small bursts, RE-CHECKING after every burst with
-- consoleStillFocused. A single `keystroke' of the whole string would be
-- one blocking call with no chance to notice focus moved mid-string;
-- bursts bound the damage of an undetected deviation to at most one
-- chunk's worth of characters, and checking BOTH conditions above (not
-- just process-frontmost, the earlier version's bug) is what actually
-- catches a same-app window-focus change, not only a different app
-- stealing focus outright.
on typeWatchingFocus(txt, procName, chunkSize)
  set n to length of txt
  set i to 1
  repeat while i <= n
    set j to i + chunkSize - 1
    if j > n then set j to n
    try
      tell application \"System Events\" to keystroke (text i thru j of txt)
    on error
      -- A transient System Events hiccup must not crash the whole script
      -- uncaught. Observed live (2026-09-11): intermittent -25211 on a
      -- fresh osascript invocation's FIRST action that sends input,
      -- despite `UI elements enabled' reliably returning true moments
      -- before and after, and despite dozens of repeated identical
      -- invocations otherwise succeeding cleanly — genuinely rare
      -- (roughly 1 in 10 across this investigation) and not reproducibly
      -- tied to any specific script shape tried. Treated exactly like a
      -- detected focus deviation, so the SAME recovery/retry path handles
      -- it regardless of root cause, instead of the whole automation
      -- attempt dying on one unlucky tick.
      return false
    end try
    if not (my consoleStillFocused(procName)) then return false
    set i to j + 1
  end repeat
  return true
end typeWatchingFocus

-- Content-level confirmation BEFORE committing with Return: select from
-- the caret back to the start of the current line (Shift+Home) and copy
-- it, so what is compared is what BricsCAD's own console actually holds
-- — not merely \"focus looked right during typing\", which typeWatchingFocus
-- already checked but cannot guarantee against every possible timing
-- window. The console exposes no AXValue (verified: no AXTextField /
-- AXTextArea anywhere in its tree), so pixel OCR would normally be the
-- only alternative — but the widget DOES support ordinary text selection
-- and Cmd+C despite that, which a live round-trip confirmed
-- (2026-09-11): typing `(setq test-verif-marker 424242)', Shift+Home,
-- Cmd+C, reading `the clipboard' back gave exactly
-- `: (setq test-verif-marker 424242)' — prompt prefix + the typed form,
-- verbatim. Matched by SUFFIX because the prompt text is not something
-- this script controls or should hard-code. The trailing Right-arrow
-- collapses the selection back to the caret so the Return that follows
-- submits cleanly rather than acting on a lingering selection.
on verifyTypedLine(expectedForm, procName)
  try
    tell application \"System Events\"
      key code 115 using shift down -- Shift+Home
      keystroke \"c\" using command down
      key code 124 -- Right arrow: collapse selection
    end tell
  on error
    -- Same reasoning as typeWatchingFocus's try: a transient System
    -- Events hiccup here must fail the verification (treated as
    -- \"could not confirm\", triggering recovery) rather than crash the
    -- whole script uncaught.
    return false
  end try
  delay 0.15
  set copiedText to \"\"
  try
    set copiedText to (the clipboard as text)
  end try
  set expectedLength to length of expectedForm
  set copiedLength to length of copiedText
  if copiedLength < expectedLength then return false
  return (text (copiedLength - expectedLength + 1) thru copiedLength of copiedText) is expectedForm
end verifyTypedLine

-- Recovery after a detected deviation (typing-time OR verification-time).
-- Order matters, and getting it wrong was itself a bug found by actually
-- running the first version of this template: Escape must be sent AFTER
-- re-establishing frontmost + re-clicking the console, not before —
-- Escape sent while some OTHER window is still key reaches THAT window,
-- not BricsCAD's console, and never actually clears the partial fragment
-- it was meant to discard. Re-activating via System Events' `set
-- frontmost of process' (not `open -a appPath') works whether or not
-- BricsCAD is a bundled .app, and cannot re-open docPath as a second
-- document the way re-running LAUNCHCOMMAND could.
on recoverConsole(procName)
  -- Every System Events call in this handler is individually swallowed
  -- (try, no re-raise) for the same reason as FOCUSCONSOLEWINDOW /
  -- CLEARCONSOLELINE: this is a best-effort recovery step with no
  -- checked return value, called right before the user sees a dialog
  -- anyway — a transient hiccup here must not crash the script in the
  -- one place that is already busy telling the human something went
  -- wrong.
  try
    tell application \"System Events\" to set frontmost of (my cadProcess()) to true
  end try
  set w to my findConsoleWindow(procName)
  if w is not missing value then
    my focusConsoleWindow(w)
    delay 0.2
    -- Escape first: if BricsCAD is genuinely mid-command (e.g. awaiting a
    -- point/click, not just idle at the base prompt), only Escape aborts
    -- that — deleting characters cannot. Then CLEARCONSOLELINE: Escape
    -- aborts a PENDING COMMAND, it does not reliably guarantee an idle
    -- prompt is textually empty, and a raw leftover fragment sitting
    -- there (not inside any command) is exactly what corrupted the very
    -- first live run of this hardening (2026-09-11).
    try
      tell application \"System Events\" to key code 53 -- Escape
    end try
    delay 0.2
    my clearConsoleLine(procName)
  end if
end recoverConsole

set procName to \"bricscad\"
set loadForm to \"(load \\\"\" & runLspFile & \"\\\")\"
set attemptLimit to 3
set attemptNum to 1
set succeeded to false
set triedF2 to false

repeat while (attemptNum <= attemptLimit) and (not succeeded)
  -- A transient failure finding the console window is now ALSO a
  -- retryable condition, not an immediate fatal error — consistent with
  -- every other step below. FINDCONSOLEWINDOW itself already degrades a
  -- System Events hiccup to \"not found\" rather than raising.
  set cmdWin to my findConsoleWindow(procName)
  -- On a genuinely fresh BricsCAD profile the console panel starts
  -- CLOSED, not merely unfocused — found live (2026-09-12) launching a
  -- brand new instance after force-quitting a hung one: no
  -- \"Historique des invites\" window existed at all until F2 (BricsCAD's
  -- own text-window toggle) was sent by hand. Tried at most ONCE per
  -- script run (repeating F2 would just re-hide it) — if the console
  -- still isn't found afterward, that is a real failure, not something
  -- to keep toggling blindly.
  if cmdWin is missing value and not triedF2 then
    set triedF2 to true
    try
      tell application \"System Events\" to tell (my cadProcess()) to key code 120 -- F2
    end try
    delay 0.5
    set cmdWin to my findConsoleWindow(procName)
  end if
  set typedOK to false
  set verifiedOK to false
  set returnSentOK to false
  if cmdWin is not missing value then
    my focusConsoleWindow(cmdWin)
    delay 0.2
    -- Every attempt, not only after a detected deviation: this script
    -- cannot assume the console starts empty. A leftover fragment from
    -- an entirely UNRELATED earlier session (this script's own click
    -- landing mid-string in it) is exactly what corrupted the first
    -- live run of this hardening.
    my clearConsoleLine(procName)
    delay 0.1

    set typedOK to my typeWatchingFocus(loadForm, procName, 8)
    if typedOK then set verifiedOK to my verifyTypedLine(loadForm, procName)

    -- The form is confirmed correct in the console at this point (if
    -- TYPEDOK and VERIFIEDOK); a transient failure sending Return ITSELF
    -- should not force a full retype — we already know the content is
    -- right — so this retries just the Return keystroke a few times
    -- before falling back to the general recovery path.
    --
    -- Success here is NOT \"key code 36 didn't throw\" — that is
    -- necessary but NOT sufficient. Observed live (2026-09-11): a run
    -- this script itself marked successful (no error thrown sending
    -- Return) left the fully-verified-correct form sitting UNCOMMITTED
    -- at the prompt, cursor blinking, nothing printed — BricsCAD never
    -- actually processed the keystroke, and the AppleScript layer had no
    -- way to know that on its own. So after each attempt, re-run
    -- VERIFYTYPEDLINE's same select+copy check: if the SAME text is
    -- STILL sitting there, Return did not register and this loops; once
    -- it is gone (submitted — cleared to a new empty prompt, or replaced
    -- by BricsCAD's own response), Return actually took effect. (Minor
    -- accepted risk: AutoCAD-lineage command lines repeat the last
    -- command on a bare Return at an EMPTY prompt, so a false negative
    -- here could in principle resend Return once too often — harmless
    -- for this specific idempotent (load ...) payload, but worth noting
    -- for any future caller of this same pattern with a non-idempotent
    -- form.)
    if typedOK and verifiedOK then
      repeat 3 times
        try
          tell application \"System Events\" to key code 36 -- Return
        end try
        delay 0.3
        if not (my verifyTypedLine(loadForm, procName)) then
          set returnSentOK to true
          exit repeat
        end if
      end repeat
    end if
  end if

  if cmdWin is not missing value and typedOK and verifiedOK and returnSentOK then
    set succeeded to true
  else
    if cmdWin is not missing value then my recoverConsole(procName)
    set dialogMessage to \"Attempt \" & attemptNum & \" of \" & attemptLimit & \".\"
    if cmdWin is missing value then
      set dialogMessage to \"alfe could not find BricsCAD's console window this attempt. Please leave BricsCAD alone until this finishes.\" & return & return & dialogMessage
    else if not typedOK then
      set dialogMessage to \"alfe is driving BricsCAD's command line and lost keyboard focus (another window became key mid-injection). Please leave BricsCAD alone until this finishes.\" & return & return & dialogMessage
    else if not verifiedOK then
      set dialogMessage to \"alfe typed into BricsCAD's command line but could not confirm the console received it correctly. Please leave BricsCAD alone until this finishes.\" & return & return & dialogMessage
    else
      set dialogMessage to \"alfe verified BricsCAD's command line was correct but could not submit it (Return kept failing). Please leave BricsCAD alone until this finishes.\" & return & return & dialogMessage
    end if
    set userDeclined to false
    set userGaveUp to false
    try
      set dialogResult to (display dialog dialogMessage ¬
        buttons {\"Cancel\", \"Retry\"} default button \"Retry\" with icon caution giving up after 60)
      if button returned of dialogResult is \"Cancel\" then set userDeclined to true
      if gave up of dialogResult then set userGaveUp to true
    on error errMsg number errNum
      -- `display dialog' raises -128 ITSELF (it does not return a normal
      -- record) when its \"Cancel\" button is clicked, or when Escape /
      -- Cmd-period is pressed while it is showing — both mean the same
      -- thing here: the user declined to retry. Caught explicitly so
      -- that path always produces OUR OWN clear error below, never a
      -- bare, easily-misread native -128 that could be mistaken for a
      -- bug (this is exactly what happened live, 2026-09-11: a -128 was
      -- reported even though the user's own account was \"I clicked
      -- Retry, not Cancel\" — the ambiguity itself was the problem, not
      -- necessarily which button was actually clicked). Any OTHER error
      -- is re-signalled unchanged, not swallowed.
      if errNum is -128 then
        set userDeclined to true
      else
        error errMsg number errNum
      end if
    end try
    if userDeclined then
      error \"macOS automation cancelled by the user after a focus deviation.\" number 4
    end if
    if userGaveUp then
      error \"macOS automation timed out waiting for the user to acknowledge a focus deviation.\" number 5
    end if
  end if
  set attemptNum to attemptNum + 1
end repeat

if not succeeded then
  error \"BricsCAD console kept losing keyboard focus; gave up after \" & attemptLimit & \" attempts.\" number 6
end if
"
  "AppleScript template for macOS automation. Injects (load
runLspFile) into BricsCAD's command line via System Events keystrokes,
targeting the AXMain=true console window specifically (locale-independent
— do not match by window title) rather than relying on the app merely
being frontmost. Typing happens in small bursts, each followed by
CONSOLESTILLFOCUSED — a conjunction of \"BricsCAD is the frontmost
process\" AND \"the console is BricsCAD's own AXFocusedWindow\", so a
same-app window-focus change (e.g. a click landing on the drawing window
instead) is caught, not only a different app stealing focus outright.
Before committing with Return, VERIFYTYPEDLINE does a CONTENT-level
check — select-to-line-start (Shift+Home), copy, compare the clipboard
against the intended text by suffix — since the console exposes no
AXValue to read directly but does support ordinary text selection and
Cmd+C. CLEARCONSOLELINE (End, Shift+Home, Backspace) runs before typing
on EVERY attempt, not only after a detected deviation: the console is a
real position-aware text field, not an append-only terminal, so a click
can land MID-STRING if anything is already sitting there uncommitted
(e.g. a leftover fragment from an unrelated earlier session) — corrupting
old and new text together, which is exactly what a live run of an
earlier version of this template did. On either kind of deviation,
RECOVERCONSOLE re-establishes frontmost + re-focuses the console BEFORE
sending Escape (Escape sent while some other window is still key would
reach THAT window and never actually clear the partial fragment — a bug
an earlier version of this template had) and then CLEARCONSOLELINE,
discards the partial input, asks the user via a dialog to stop
interfering (its \"Cancel\"/Escape/Cmd-period path is caught explicitly
so a decline always raises OUR OWN clear error, never a bare, easily
misread native -128), and the whole command is retried from scratch (not
a character-level resume — the console's readable state, even via the
clipboard trick, is only ever a snapshot taken by asking, not a live
value that could be diffed against safely mid-stream). Bounded to a few
attempts. On a genuinely fresh BricsCAD profile the console panel can
start CLOSED rather than merely unfocused; F2 (BricsCAD's own text-window
toggle) is tried once if FINDCONSOLEWINDOW comes up empty. Every System
Events call that can throw is individually caught and treated as a
retryable deviation rather than crashing the script uncaught — including
Return itself, whose success is confirmed by re-checking the line is
actually gone, not merely that the keystroke call didn't raise (a run
that raised nothing still once left the verified-correct form sitting
un-submitted at the prompt). FOCUSCONSOLEWINDOW's click targets a
FRACTION of the console window's own height, not a fixed offset from its
bottom edge, so it cannot land on the macOS Dock when the window happens
to sit low on screen. Requires an interactive session and Accessibility
permission for the process running osascript. See
issues/closed/alfe-bricscad-automation-macos-osascript.issue.")

(defun macos-app-bundle-for (executable-path)
  "The .app bundle enclosing EXECUTABLE-PATH — e.g.
/Applications/BricsCAD V26.app/Contents/MacOS/bricscad
-> /Applications/BricsCAD V26.app — or NIL when the path is not inside
a bundle. Needed because AppleScript must address the app by its real
bundle name, not by the unix binary's name."
  (when executable-path
    (let* ((path (uiop:ensure-directory-pathname
                  (make-pathname :name nil :type nil :version nil
                                 :defaults (pathname executable-path))))
           (components (pathname-directory path)))
      (let ((tail (member-if (lambda (component)
                               (and (stringp component)
                                    (let ((n (length component)))
                                      (and (> n 4)
                                           (string-equal ".app" component
                                                         :start2 (- n 4))))))
                             (reverse components))))
        (when tail
          ;; TAIL is the reversed list from the .app component down to :absolute;
          ;; re-reverse to rebuild the bundle's own directory pathname.
          (namestring
           (make-pathname :directory (reverse tail)
                          :name nil :type nil :version nil
                          :defaults path)))))))

(defparameter +applescript-has-doc-check+
  "set alreadyHasDoc to false
try
  tell application \"System Events\"
    tell (my cadProcess())
      repeat with w in windows
        try
          if (subrole of w is \"AXStandardWindow\") and (name of w is not missing value) and ((length of (name of w)) > 0) and ((name of w) does not contain \"bricscad\") then
            set alreadyHasDoc to true
            exit repeat
          end if
        end try
      end repeat
    end tell
  end tell
end try"
  "AppleScript setting alreadyHasDoc: does the process cadPid already show a
document/console window -- the exclusion-by-product-name signal of
FINDCONSOLEWINDOW.")

(defun %applescript-launch-command (executable-path &optional template-path
                                    &key (policy :launch) pid)
  "The AppleScript fragment the launcher uses to bring BricsCAD up.
Prefers the enclosing .app bundle with `open -a' (the supported way to
launch a macOS GUI app); falls back to running the binary directly in
the background when the executable is not inside a bundle. AppleScript's
`quoted form of' does the shell quoting, so a path with spaces — the
normal case, \"BricsCAD V26.app\" — is safe.

When TEMPLATE-PATH is given, it is opened WITH the app — but ONLY when
no document is already open, checked at RUNTIME (the emitted
AppleScript, not this Lisp function, decides that: BricsCAD's state can
change between when this string is generated and when the launcher
actually executes). Opening a document is not a nicety on a cold start:
`keystroke' types into the frontmost window, and a BricsCAD with no
drawing open shows its Start page, which has no command line to receive
the text (2026-08-01 macOS probe: keystrokes reached a focused BricsCAD
and still executed nothing, traced to exactly this). But it is actively
HARMFUL when BricsCAD is already running WITH a document open: found
live (2026-09-12, alfe-bricscad-automation-macos-reopens-welcome-page)
that `open -a app docPath' against that state can knock its main window
back to the Welcome/Start page instead of reusing the existing session —
disconnecting the console from any active drawing context, with
keystrokes then landing nowhere and no error surfaced anywhere.

The check is NOT \"is BricsCAD running\" — found live that this is too
coarse: a freshly-launched BricsCAD that is running but has not yet had
any document opened (sitting on its own Start page, exactly the state a
truly cold launch passes through) needs docPath just as much as no
process at all does, and a bare running-process check would wrongly skip
it there too, leaving no command line to type into — the very problem
docPath exists to solve. The check is instead \"does a document/console
window already exist\" — the SAME exclusion signal FINDCONSOLEWINDOW
uses (a standard window whose name does not contain \"bricscad\", the
product name, which stays constant and untranslated regardless of which
document is open): if one already exists, skip docPath; otherwise pass
it, whether that is because BricsCAD is not running yet or because it is
running with nothing open. Nor is this a return to the reserved-word
`running' process probe Round 6 removed for plain ACTIVATION — `open -a'
alone stays genuinely idempotent there; this only decides the SEPARATE,
non-idempotent docPath side effect on that same call.

WHICH INSTANCE (alfe-cad-launch-new-by-default, pjb 2026-10-23). POLICY
:LAUNCH (the default) starts a NEW BricsCAD with `open -n -a' (or the bare
binary), and cadPid is the process that appeared; a fresh instance has no
document, so TEMPLATE-PATH is always opened with it. POLICY :ATTACH uses
the running one: the one named by PID, or else the one `open -a' brings
forward (the longest-running, measured by probe cad-instances) -- an error,
not a launch, when none runs. The document check above applies to an
attach only, and with a PID it cannot open the drawing in THAT instance
(`open' goes through LaunchServices), so a drawing-less instance is an
error there."
  (let* ((bundle (macos-app-bundle-for executable-path))
         (open-doc (if template-path
                       " & \" \" & quoted form of docPath"
                       ""))
         (wait-new-pid
           "repeat ${STARTUPWAIT} times
  repeat with p in my cadPids()
    if pidsBefore does not contain (contents of p) then set cadPid to (contents of p) as integer
  end repeat
  if cadPid is not 0 then exit repeat
  delay 1
end repeat
if cadPid is 0 then error \"the BricsCAD this run launched did not appear within ${STARTUPWAIT}s.\" number 1"))
    (ecase policy
      (:launch
       (if bundle
           (format nil "set pidsBefore to my cadPids()
do shell script \"open -n -a \" & quoted form of appPath~A
~A" open-doc wait-new-pid)
           (format nil "set pidsBefore to my cadPids()
do shell script quoted form of appPath & \" > /dev/null 2>&1 &\"
~A" wait-new-pid)))
      (:attach
       (cond
         (pid
          (format nil "set cadRunning to my cadPids()
if cadRunning does not contain \"~D\" then error \"--attach-pid ~:*~D: no running BricsCAD has this process id.\" number 1
set cadPid to ~:*~D~@[
~A
if not alreadyHasDoc then error \"BricsCAD process ~D has no drawing open, so no command line to type into: open one in it, then run again.\" number 1~]"
                  pid
                  (and template-path +applescript-has-doc-check+)
                  pid))
         (t
          (format nil "set cadRunning to my cadPids()
if (count of cadRunning) is 0 then error \"--backend attach: no BricsCAD is running.\" number 1
~A
repeat 10 times
  try
    tell application \"System Events\" to set frontPid to unix id of first application process whose frontmost is true
    if cadRunning contains (frontPid as text) then
      set cadPid to frontPid
      exit repeat
    end if
  end try
  delay 1
end repeat
if cadPid is 0 then set cadPid to (item 1 of cadRunning) as integer~@[
~A
if alreadyHasDoc then
  -- a drawing is open: nothing to open
else
  do shell script \"open -a \" & quoted form of appPath & \" \" & quoted form of docPath
end if~]"
                  (if bundle
                      "do shell script \"open -a \" & quoted form of appPath"
                      "-- not a bundle: nothing to activate")
                  (and template-path bundle +applescript-has-doc-check+))))))))

(defparameter +bricscad-applescript-startup-wait+ "60"
  "How many seconds the launcher waits for BricsCAD to become the
frontmost application before typing into it. This is a BOUND on a poll,
not a fixed sleep: the script types as soon as the CAD has focus, and
gives up (non-zero, so alfe aborts at once) if it never does. A fixed
delay is unusable here — too short and the keystrokes go to the
terminal, too long and every run pays for it. Override with
$ALFE_BRICSCAD_STARTUP_DELAY.")

(defun %applescript-record-pid (file)
  "AppleScript: write cadPid and that process's start time (`ps -o lstart=')
to FILE, one per line. alfe watches that process during the run and, when it
LAUNCHED it, ends it at the shutdown -- the AppleScript launcher has exited by
then (alfe-cad-lifecycle-rules)."
  (format nil "~%do shell script \"{ echo \" & cadPid & \"; ps -o lstart= -p \" & cadPid & \"; } > \" & quoted form of \"~A\""
          (applescript-escape (uiop:native-namestring file))))

(defun %macos-cad-process (workdir name)
  "The (PID START-TIME) the AppleScript launcher recorded in WORKDIR's NAME
\(launched-cad-pid.txt or attached-cad-pid.txt), or NIL."
  (let ((lines (ignore-errors (uiop:read-file-lines (merge-pathnames name workdir)))))
    (and (>= (length lines) 2)
         (let ((pid (ignore-errors (parse-integer (first lines)))))
           (and pid (list pid (string-trim '(#\Space #\Tab #\Return) (second lines))))))))

(defun %macos-automation-p (session)
  (and (macos-p) (eq (bricscad-session-variant session) :automation)))

(defun emit-launcher-applescript (path &key runtime-load-path executable-path
                                            template-path (policy :launch) pid)
  "Write the macOS AppleScript launcher to PATH. EXECUTABLE-PATH is the
discovered bricscad binary; the launcher addresses its enclosing .app
bundle (see MACOS-APP-BUNDLE-FOR) rather than guessing an app name.
TEMPLATE-PATH, when given, is opened with it so the CAD has a drawing —
and therefore a command line — to type into. POLICY (:launch, the default,
or :attach) and PID choose the instance: see %APPLESCRIPT-LAUNCH-COMMAND."
  (let* ((bundle (or (macos-app-bundle-for executable-path) executable-path ""))
         ;; :escape #'identity — this template is AppleScript, not VBScript.
         ;; The two path values are escaped here (they land inside AppleScript
         ;; string literals); LAUNCHCOMMAND is a code fragment and must go in
         ;; verbatim.
         (text (substitute-placeholders
                *bricscad-applescript-template*
                `(("RUNLSPFILE"    . ,(applescript-escape (namestring runtime-load-path)))
                  ("APPPATH"       . ,(applescript-escape (namestring bundle)))
                  ("DOCPATH"       . ,(applescript-escape
                                       (if template-path (namestring template-path) "")))
                  ("EXEPATH"       . ,(applescript-escape
                                       (if executable-path (namestring executable-path) "")))
                  ("LAUNCHCOMMAND" . ,(concatenate
                                       'string
                                       (%applescript-launch-command
                                        executable-path template-path
                                        :policy policy :pid pid)
                                       (%applescript-record-pid
                                        (merge-pathnames
                                         (if (eq policy :attach)
                                             "attached-cad-pid.txt"
                                             "launched-cad-pid.txt")
                                         (uiop:pathname-directory-pathname
                                          runtime-load-path)))))
                  ("STARTUPWAIT"   . ,(or (uiop:getenv "ALFE_BRICSCAD_STARTUP_DELAY")
                                          +bricscad-applescript-startup-wait+))
                  ("FOCUSLOG"      . ,(applescript-escape
                                       (namestring
                                        (merge-pathnames
                                         "launcher-focus.txt"
                                         (uiop:ensure-directory-pathname
                                          (make-pathname
                                           :name nil :type nil :version nil
                                           :defaults (pathname runtime-load-path))))))))
                :escape #'identity)))
    (with-open-file (out path :direction :output
                              :if-exists :supersede
                              :if-does-not-exist :create
                              :external-format :utf-8)
      (write-string text out))
    path))

;;; --- launch argv ---------------------------------------------------

(defun macos-automation-opt-in-p ()
  "True only on macOS, when $ALFE_ENABLE_MACOS_AUTOMATION is set to a
non-empty value other than \"0\". Does not affect Windows (already
fully supported) or Linux (never implemented — BUILD-LAUNCH-ARGV's
:automation branch still errors there regardless of this opt-in).

This is OPTION B of alfe-bricscad-automation-macos: the macOS refusal
in CHOOSE-EFFECTIVE-MODE stays the default, but can be explicitly
relaxed to debug the osascript/AppleScript path against a real
BricsCAD, interactively, at the machine. See
issues/closed/alfe-bricscad-automation-macos-osascript.issue."
  (and (macos-p)
       (let ((v (uiop:getenv "ALFE_ENABLE_MACOS_AUTOMATION")))
         (and v (plusp (length v)) (not (string= v "0"))))))

(defun choose-effective-mode (backend cli-mode &optional attach-p)
  "Translate the CLI's :auto / :batch / :automation into the
backend's variant slot. :auto picks :batch on every platform when the
CLI binary is found, else :automation.

Windows batch is `bricscad.exe -B run.scr` — the same GUI-exe + script
mechanism macOS/Linux use, which is simpler and far more robust than the
COM/VBScript bridge (no SendCommand timing, no modal security/startup
dialogs silently swallowing the (load)). The VBScript automation path
remains available via an explicit --mode automation.

AUTOMATION IS WINDOWS-ONLY. pjb, 2026-08-14, taking option A of
alfe-bricscad-automation-macos: \"sur macos, les scripts ne marchent pas
en combinaison avec --automation\". The macOS route drove BricsCAD through
an AppleScript that types into the app; five rounds of CI eliminated five
hypotheses and found no working path, and the remaining ones cannot be
tested from a headless job. Rather than leave a mode that launches a CAD
and times out 240 s later, it now fails HERE — before anything is emitted
or spawned — with the same BACKEND-NOT-AVAILABLE :NO-AUTOMATION that
Linux has always given.

The refusal is in this function rather than in BUILD-LAUNCH-ARGV because
this is where the variant is decided, and both the emitter and the argv
builder come through here: putting it here is what makes the failure
immediate instead of arriving after launcher.applescript has been
written.

The AppleScript emitter, the Accessibility preflight and the launcher
state reporting are DELIBERATELY KEPT. They are what made the five
investigation rounds interpretable, and option B of the ticket — driving
the emitted launcher by hand at the machine — is still open, and is now
reachable behind MACOS-AUTOMATION-OPT-IN-P ($ALFE_ENABLE_MACOS_AUTOMATION):
with the opt-in unset, macOS behaves EXACTLY as before this function grew
the check; with it set, this refusal is skipped and BUILD-LAUNCH-ARGV's
existing macOS :automation branch (osascript launcher.applescript) is
reached, now with a hardened launcher — see
*BRICSCAD-APPLESCRIPT-TEMPLATE*."
  (let ((variant (case cli-mode
                   (:auto
                    (if (bricscad-backend-executable-path backend)
                        :batch
                        :automation))
                   ((:batch :automation) cli-mode))))
    ;; ATTACH-P: --backend attach / --attach-pid. Attaching to a running
    ;; BricsCAD on macOS is an explicit request for the AppleScript path --
    ;; at the machine, by a person, which is what the opt-in is for -- so it
    ;; counts as the opt-in (alfe-cad-launch-new-by-default).
    (when (and (eq variant :automation)
               (not (windows-p))
               (not (and attach-p (macos-p)))
               (not (macos-automation-opt-in-p)))
      (error 'backend-not-available
             :backend :bricscad
             :code :no-automation
             :message
             (if (eq cli-mode :automation)
                 "BricsCAD --mode automation is not supported on this OS (Windows only). Use --mode batch, which is the default when the BricsCAD CLI is found, or set ALFE_ENABLE_MACOS_AUTOMATION=1 to opt into the experimental macOS AppleScript path (see alfe-bricscad-automation-macos-osascript.issue)."
                 "BricsCAD CLI executable not found, and --mode automation is not supported on this OS (Windows only), so there is no fallback. Install BricsCAD or point alfe at it, or set ALFE_ENABLE_MACOS_AUTOMATION=1 to opt into the experimental macOS AppleScript path.")))
    variant))

(defun %attach-requested-p (cli-options)
  "True when CLI-OPTIONS ask to attach to a running BricsCAD (--backend attach,
or --attach-pid, which APPLY-CAD-INSTANCE-POLICY turned into it)."
  (and cli-options
       (eq :attach (alfe.cli:cli-options-backend-variant cli-options))))

(defun build-launch-argv (backend protocol-session
                          &key (mode :auto) dwg attach-p)
  "Return the argv list to launch the BricsCAD engine for SESSION
under MODE. The returned list has the binary in CAR; the caller
typically hands it to UIOP:LAUNCH-PROGRAM."
  (let ((variant (choose-effective-mode backend mode attach-p))
        (binary  (bricscad-backend-executable-path backend))
        (workdir (alfe.protocol.file:protocol-session-workdir protocol-session)))
    (case variant
      (:batch
       (let ((scr (merge-pathnames "run.scr" workdir))
             (template (or dwg (bricscad-backend-template-path backend)
                           (discover-bricscad-template
                            :executable-path binary :workdir workdir)))
             (profile (bricscad-backend-profile backend)))
         (append (list binary)
                 ;; Windows-only: /Automation starts BricsCAD WITHOUT its main
                 ;; frame window. It is a BricsCAD executable startup switch
                 ;; (Bricsys "Startup options" doc), NOT ALFE's COM `--mode
                 ;; automation' backend — the direct /b file-protocol still
                 ;; drives the run. Bricsys documents it as combinable with /B
                 ;; and useful for non-COM batch; the loaded script must close
                 ;; BricsCAD on completion (run.scr already does). Not passed on
                 ;; macOS/Linux, where the switch does not exist. It precedes
                 ;; the template + /b pair, matching the documented example
                 ;; `bricscad.exe /automation /B <script.scr>'.
                 ;; See alfe-bricscad-batch-hidden-ui.issue.
                 (when (windows-p) (list "/Automation"))
                 ;; NOT (namestring template): the template is usually a
                 ;; STRING already, and NAMESTRING re-parses it with this
                 ;; Lisp's rules -- on CCL "C:/t.dwt" came out "C\:/t.dwt".
                 (when template (list (cad-argument-path template)))
                 ;; User profile: the /p (Windows) or -P (Unix) switch. This
                 ;; is how a pure-CAD run avoids the runner's default profile
                 ;; auto-loading a heavy vertical application (EPURE/SCHMS+),
                 ;; whose on-startup load runs on the single LISP/UI thread
                 ;; and blocks the /b script from ever running (the "stuck at
                 ;; BOOTING, run.scr never executes" symptom). Point it at a
                 ;; clean profile with an empty Startup Suite.
                 (when profile (list (if (windows-p) "/p" "-P") profile))
                 ;; Script switch is platform-specific: Unix builds take
                 ;; -B, the Windows (AutoCAD-lineage) CLI takes /b. Passing
                 ;; -B on Windows opens the GUI but silently ignores the
                 ;; script -- the "drawing shows but run.scr never runs,
                 ;; stuck at BOOTING" symptom.
                 (list (if (windows-p) "/b" "-B") (cad-argument-path scr)))))
      (:automation
       (cond
         ((windows-p)
          (list "cscript" "//nologo"
                (cad-argument-path
                 (merge-pathnames "bridge-bricscad.vbs" workdir))))
         ((macos-p)
          (list "osascript"
                (cad-argument-path
                 (merge-pathnames "launcher.applescript" workdir))))
         (t
          (error 'backend-not-available
                 :backend :bricscad
                 :code :no-automation
                 :message "BricsCAD automation mode is not supported on this OS.")))))))

;;; --- session subclass + START-ENGINE ------------------------------

(defstruct (bricscad-session
            (:include session)
            (:constructor %make-bricscad-session)
            (:copier nil))
  "Live state of a BricsCAD-driven session. Carries the underlying
file-protocol session plus the launched engine's PROCESS-INFO so
SHUTDOWN can terminate it."
  (protocol-session nil)
  (process-info     nil)
  (variant          nil)
  ;; The files the launched process's console is redirected into
  ;; (MAKE-CONSOLE-CAPTURE; alfe-accoreconsole-console-pipe-not-drained).
  (console-capture  nil))

(defmethod prepare-workdir ((backend bricscad-backend) workdir-root &key)
  (let ((workdir (if workdir-root
                     (uiop:ensure-directory-pathname workdir-root)
                     (make-fresh-workdir :bricscad))))
    (ensure-directories-exist workdir)
    workdir))

;;; --- corrupt-CUI guard --------------------------------------------
;;;
;;; A corrupt per-user default.cui pops a modal at STARTUP -- "CUI File Error:
;;; ... invalid document structure" with a No/Yes "restore from a backup?"
;;; prompt -- BEFORE any command runs, so the `-'/`_'/`.' command prefixes
;;; can't help. On a headless/batch run that modal stalls the launch until it
;;; times out. The file is the WRITABLE user copy (a pristine template lives
;;; read-only in the app bundle), so if it is unreadable we quarantine it and
;;; BricsCAD regenerates a fresh one on the next launch.

(defun bricscad-user-cui-candidates ()
  "The writable per-user default.cui files BricsCAD loads at startup. Version-
and locale-specific (e.g. .../BricsCAD/V26x64/en_US/Support/default.cui), so
glob both levels."
  (let ((roots
          (cond
            ((macos-p)
             (let ((home (uiop:getenv "HOME")))
               (when home
                 (list (format nil "~A/Library/Application Support/Bricsys/BricsCAD/" home)))))
            ((windows-p)
             (let ((appdata (uiop:getenv "APPDATA")))
               (when appdata (list (format nil "~A/Bricsys/BricsCAD/" appdata)))))
            (t
             (let ((home (uiop:getenv "HOME")))
               (when home
                 (list (format nil "~A/.local/share/Bricsys/BricsCAD/" home))))))))
    (loop for root in (remove nil roots)
          append (ignore-errors
                  (directory (merge-pathnames "*/*/Support/default.cui"
                                              (uiop:ensure-directory-pathname root)))))))

(defun cui-file-corrupt-p (path)
  "True iff PATH exists but is empty or does not begin — after an optional
Unicode BOM and leading whitespace — with a `<' (0x3C) tag. The CUI is XML;
\"invalid document structure at line 1, char 1\" is exactly a file that does not
open with a tag. Read as OCTETS so a valid BOM-prefixed CUI (BricsCAD writes a
UTF-8 BOM `EF BB BF' before `<?xml' — the fr_FR default.cui does) is NOT
mistaken for garbage. An ABSENT file is not corrupt (BricsCAD creates it); an
unreadable file is left alone (NIL). Conservative on purpose — a false positive
renames the user's real customization aside."
  (ignore-errors
   (with-open-file (in path :direction :input
                            :element-type '(unsigned-byte 8)
                            :if-does-not-exist nil)
     (when in
       (let* ((buf (make-array 64 :element-type '(unsigned-byte 8)))
              (n (read-sequence buf in)))
         (if (zerop n)
             t                                     ; empty -> corrupt
             (let ((i 0))
               ;; Skip a leading BOM: UTF-8 (EF BB BF) or UTF-16 (FF FE / FE FF).
               (cond
                 ((and (>= n 3) (= (aref buf 0) #xEF) (= (aref buf 1) #xBB) (= (aref buf 2) #xBF))
                  (setf i 3))
                 ((and (>= n 2) (member (aref buf 0) '(#xFF #xFE)) (member (aref buf 1) '(#xFF #xFE)))
                  (setf i 2)))
               ;; Skip whitespace, incl. the UTF-16 zero bytes between chars.
               (loop while (and (< i n) (member (aref buf i) '(32 9 10 13 12 0)))
                     do (incf i))
               (cond
                 ((>= i n) t)                      ; BOM/whitespace only -> corrupt
                 ((= (aref buf i) #x3C) nil)       ; opens with `<' -> OK
                 (t t)))))))))                     ; some other byte -> corrupt

(defun quarantine-corrupt-bricscad-cui ()
  "Rename any corrupt per-user default.cui aside so BricsCAD regenerates a fresh
one from its bundled template instead of popping a startup modal that stalls a
batch launch. Renames (never deletes) and logs. Opt out with
$ALFE_NO_CUI_REPAIR. Returns the list of quarantined paths."
  (unless (let ((v (uiop:getenv "ALFE_NO_CUI_REPAIR"))) (and v (plusp (length v))))
    (loop for cui in (bricscad-user-cui-candidates)
          when (cui-file-corrupt-p cui)
            append (let ((aside (format nil "~A.corrupt-~D"
                                        (namestring cui) (get-universal-time))))
                     (handler-case
                         (progn
                           (rename-file cui (pathname aside))
                           (log-warn "backend BRICSCAD: quarantined corrupt CUI ~A -> ~A; BricsCAD will regenerate it"
                                     (namestring cui) (file-namestring aside))
                           (list cui))
                       (error (e)
                         (log-warn "backend BRICSCAD: corrupt CUI ~A could not be quarantined (~A); a startup modal may stall this run"
                                   (namestring cui) e)
                         nil))))))

;;; --- encoding situations: the console INPUT direction ---------------------
;;;
;;; -Econsole[-out] picks the codec the drain decodes BricsCAD's output with
;;; (ALFE.CLI:RESOLVED-CONSOLE-ENCODING). The INPUT direction has nothing to
;;; act on: the console device is fixed by the product (GUI console: full
;;; Unicode on macOS V26, cp1252 on Windows V25 -- encoding-situations section
;;; 7.2), and alfe's input to BricsCAD does not go through it -- forms travel
;;; over the file-IPC protocol. Accepting -Econsole-in silently is what the
;;; situations rule forbids (section 4: a product-fixed situation is warned
;;; about and ignored), so say so, as the AutoCAD backend does for -Econsole.

(defvar *bricscad-console-input-option-warned* nil
  "True once the -Econsole-in-is-ignored warning was given this run.")

(defun bricscad-console-input-warning (cli-options)
  "The warning text for an explicit console INPUT encoding under BricsCAD
(-Econsole-in, or a bare -Econsole, which sets both directions), or NIL when
none was given. The bare -E never counts: it does not reach the console."
  (let ((requested (and cli-options
                        (clautolisp.autolisp-cli:cli-situation-encoding-explicit
                         cli-options "console" "in"))))
    (when requested
      (format nil "backend BRICSCAD: the console input encoding is fixed by the ~
product (GUI console: macOS full Unicode, Windows cp1252) and alfe's input does ~
not go through the console device (forms travel over the file protocol); ~
-Econsole-in ~A is ignored. -Econsole-out (or -Econsole) still selects the codec ~
alfe decodes BricsCAD's output with." requested))))

(defun %warn-bricscad-console-input (cli-options)
  "Log BRICSCAD-CONSOLE-INPUT-WARNING once per run. Returns T when it warned."
  (let ((text (bricscad-console-input-warning cli-options)))
    (when (and text (not *bricscad-console-input-option-warned*))
      (setf *bricscad-console-input-option-warned* t)
      (log-warn "~A" text)
      t)))

(defmethod start-engine ((backend bricscad-backend) workdir
                         &key dialect host mock-input bootstrap-phase
                              interactive-p
                              dwg
                              load-encoding
                              io-encoding
                              source-encoding
                              file-read-encoding file-write-encoding
                              console-in-encoding console-out-encoding
                              cadstdio-in-encoding cadstdio-out-encoding
                              log-encoding
                              terminal-in-encoding terminal-out-encoding
                              cli-options version-text
                              (mode :auto)
                              (launcher #'uiop:launch-program)
                              (wait-for-ready t)
                              (ready-timeout 30))
  "Build the file-protocol session, emit the launch artefacts
(run.scr / bridge-bricscad.vbs / launcher.applescript), spawn the
engine via LAUNCHER, and wait for the runtime to publish READY 0.

The :launcher knob lets the test suite substitute a thread-based
mock CAD for the real engine; the production code path passes
UIOP:LAUNCH-PROGRAM. WAIT-FOR-READY can be turned off when the
test driver is responsible for the state walk.

The encoding keywords (LOAD-ENCODING / IO-ENCODING and the per-situation
SOURCE-ENCODING ... TERMINAL-OUT-ENCODING) are accepted but not read here: the
BricsCAD boundaries resolve their situations from CLI-OPTIONS where they are
applied -- -Esource rides on each -l action (:encoding, used when the
source is staged), the drain codec from
ALFE.CLI:RESOLVED-CONSOLE-ENCODING (explicit -Econsole[-out] / -Ecadstdio only),
and an explicit -Econsole-in is warned about and ignored
(%WARN-BRICSCAD-CONSOLE-INPUT: the console device is product-fixed and alfe's
input does not go through it). -Efile-write reaches the CAD's OPEN as ,ccs=
where BricsCAD honours it (ALFE.BACKEND.CAD-COMMON:CAD-OPEN-WRITE-CCS ->
*ALFE-OPEN-WRITE-CCS*), and is warned about elsewhere. The terminal is alfe's
own."
  ;; DIALECT is currently irrelevant on the CAD side: the AutoLISP
  ;; dialect lives inside the CAD engine and is not swappable from
  ;; outside. HOST is meaningful only to clautolisp.
  (declare (ignore host mock-input dialect load-encoding io-encoding
                   source-encoding file-read-encoding file-write-encoding
                   console-in-encoding console-out-encoding
                   cadstdio-in-encoding cadstdio-out-encoding
                   log-encoding terminal-in-encoding terminal-out-encoding))
  (log-verbose "backend BRICSCAD: starting engine (mode ~A)" mode)
  ;; A product-fixed situation is warned about, never silently ignored.
  (%warn-bricscad-console-input cli-options)
  (log-debug "backend BRICSCAD: workdir = ~A" workdir)
  ;; The drawing the CLI hands over (--dwg, or --template's per-run copy)
  ;; is the one BricsCAD opens: the launch reads the backend's TEMPLATE-PATH,
  ;; which DETECT only fills from $AUTOLISP_DWG -- a --dwg / --template used
  ;; to be dropped here, BricsCAD then starting on a new Dessin1.dwg
  ;; (verify:alfe-template:windows, job 17461973387). One backend per alfe
  ;; run, so this does not outlive the invocation.
  (when (and dwg (probe-file dwg))
    (setf (bricscad-backend-template-path backend)
          (uiop:native-namestring (truename dwg))))
  ;; --ready-timeout, else the mode's default, never less than --timeout
  ;; (EFFECTIVE-READY-TIMEOUT; alfe-cad-lifecycle-rules, timeouts).
  (when cli-options
    (setf ready-timeout
          (alfe.backend.cad-common::effective-ready-timeout
           cli-options (choose-effective-mode backend mode))))
  (log-debug "backend BRICSCAD: ready-timeout = ~A s; wait-for-ready = ~A"
             ready-timeout wait-for-ready)
  ;; A corrupt per-user default.cui pops a startup modal that stalls a batch
  ;; launch; quarantine it first so BricsCAD regenerates a clean one.
  (quarantine-corrupt-bricscad-cui)
  (handler-case
      (let* (;; Both assets, or a BACKEND-BOOTSTRAP-ERROR naming what is
             ;; missing and where it was looked for -- before the engine
             ;; is launched (alfe-installed-runtime-prefix-discovery).
             (assets (multiple-value-list (require-runtime-assets :bricscad)))
             (runtime-source (first assets))
             (bootstrap-source (second assets))
             (protocol (alfe.protocol.file:init-session
                        workdir
                        :runtime-lsp-source runtime-source
                        :bootstrap-lsp-source bootstrap-source))
             (staged-runtime
               (when runtime-source
                 (alfe.protocol.file:stage-runtime-lsp protocol)))
             (staged-bootstrap
               (when bootstrap-source
                 (alfe.protocol.file:stage-bootstrap-lsp protocol)))
             (run-common
               (alfe.protocol.file:emit-run-common-lsp
                protocol
                :bootstrap-phase bootstrap-phase
                :use-remote-protocol-p t
                :quit-on-finish-p (not interactive-p)
                ;; macOS AppleScript automation: no run.scr will quit the CAD
                ;; alfe launched; it quits itself after the session
                :quit-after-session-p (and (macos-p)
                                           (eq (choose-effective-mode
                                                backend mode (%attach-requested-p cli-options))
                                               :automation)
                                           (not (%attach-requested-p cli-options)))
                :debug-p (and cli-options
                              (eq :debug
                                  (alfe.cli:cli-options-verbosity cli-options)))
                :cli-options cli-options
                :version-text version-text
                :backend-name "BRICSCAD"
                :variant (choose-effective-mode backend mode
                                                (%attach-requested-p cli-options))
                ;; -Efile-write forwarded to OPEN as ,ccs= where BricsCAD
                ;; honours it (Windows: UTF-8 / UTF-16LE); warned otherwise.
                :open-write-ccs (alfe.backend.cad-common:cad-open-write-ccs
                                 :bricscad cli-options))))
        ;; G2: how the drain decodes BricsCAD's console output. :AUTO
        ;; (default) keeps the robust cascade — behaviour-preserving.
        (setf (alfe.protocol.file:protocol-session-console-encoding protocol)
              (alfe.cli:resolved-console-encoding cli-options))
        (log-debug "backend BRICSCAD: bootstrap LSP source = ~A" bootstrap-source)
        (log-debug "backend BRICSCAD: runtime LSP source = ~A" runtime-source)
        (cond
          (staged-bootstrap
           (log-debug "backend BRICSCAD: staged bootstrap -> ~A" staged-bootstrap))
          (bootstrap-source
           (log-warn "backend BRICSCAD: bootstrap source ~A resolved but staging returned NIL"
                     bootstrap-source))
          (t
           (log-warn "backend BRICSCAD: bootstrap LSP not staged")))
        (cond
          (staged-runtime
           (log-debug "backend BRICSCAD: staged runtime -> ~A" staged-runtime))
          (runtime-source
           (log-warn "backend BRICSCAD: runtime source ~A resolved but staging returned NIL"
                     runtime-source))
          (t
           (log-warn "backend BRICSCAD: runtime LSP not staged")))
        (log-debug "backend BRICSCAD: emitted run-common.lsp -> ~A" run-common)
        (log-debug "backend BRICSCAD: protocol status file -> ~A"
                   (alfe.protocol.file:protocol-session-status-path protocol))
        ;; Emit the engine-side launcher in the right shape.
        (let ((variant (choose-effective-mode backend mode
                                              (%attach-requested-p cli-options))))
          (log-verbose "backend BRICSCAD: effective mode = ~A" variant)
          ;; Under --verbose, say whether the interactive desktop is available;
          ;; BricsCAD --mode automation is COM too and needs it
          ;; (autocad-com-fails-in-disconnected-windows-session).
          (alfe.backend.cad-common:announce-gui-availability "backend BRICSCAD" variant)
          (refuse-script-lines-outside-batch :bricscad cli-options variant)
          (case variant
            (:batch
             ;; Batch always launches the CAD, so it always quits it -- after
             ;; an interactive session too (alfe-cad-lifecycle-rules, rule 2):
             ;; a run.scr without _QUIT left BricsCAD to be terminated.
             (let* ((quit-line-p (not (script-quit-leaves-bricscad-running-p
                                         (bricscad-backend-executable-path backend))))
                    (scr (emit-run-scr workdir run-common :quit-on-finish-p t
                                                          :quit-line-p quit-line-p
                                                          :script-lines
                                                          (and cli-options
                                                               (clautolisp.autolisp-cli:cli-options-script-lines
                                                                cli-options)))))
               (unless quit-line-p
                 (log-verbose "backend BRICSCAD: BricsCAD V~D on MS-Windows: its script's QUIT would leave it running; run.scr closes the drawing and alfe closes its window"
                              (bricscad-major-version (bricscad-backend-executable-path backend))))
               (log-debug "backend BRICSCAD: wrote run.scr (quit-on-finish-p ~A, quit line ~A) -> ~A"
                          t quit-line-p scr)))
            (:automation
             (cond
               ((windows-p)
                (let ((vbs (merge-pathnames "bridge-bricscad.vbs" workdir))
                      (pid (and cli-options
                                (alfe.cli:cli-options-attach-pid cli-options))))
                  (when pid
                    (check-com-attach-pid :bricscad "BricscadApp.AcadApplication"
                                          pid workdir))
                  (emit-bridge-vbs
                   vbs
                   :ready-secs ready-timeout
                   :drawing-path dwg
              :runtime-load-path run-common
                   :status-path (alfe.protocol.file:protocol-session-status-path protocol)
                   :error-path  (alfe.protocol.file:protocol-session-stderr-path protocol)
                   ;; Always trace the COM bridge into the workdir. Under
                   ;; --keep-workdir this file survives and shows exactly
                   ;; how far the bridge got (attach vs create, doc count,
                   ;; whether SendCommand was dispatched) -- the missing
                   ;; piece when BricsCAD sits at BOOTING and never runs
                   ;; run-common.lsp.
                   :debug-path  (merge-pathnames "bridge-vbs.log" workdir)
                   :com-mode    (cad-com-mode cli-options "BRICSCAD_COM_MODE")
                   :progid      (bricscad-com-progid
                                 (bricscad-backend-executable-path backend)))
                  (log-debug "backend BRICSCAD: wrote bridge-bricscad.vbs -> ~A" vbs)))
               ((macos-p)
                (let ((apl (merge-pathnames "launcher.applescript" workdir)))
                  (emit-launcher-applescript
                   apl :runtime-load-path run-common
                       :executable-path (bricscad-backend-executable-path backend)
                       ;; Launch a new BricsCAD unless asked to attach.
                       :policy (if (%attach-requested-p cli-options) :attach :launch)
                       :pid (and cli-options
                                 (alfe.cli:cli-options-attach-pid cli-options))
                       ;; Open a drawing with the app: no document, no command
                       ;; line, nowhere for the keystrokes to land.
                       ;;
                       ;; The backend's cached TEMPLATE-PATH wins first, as
                       ;; before — the actual fix for the bug this comment
                       ;; used to describe here lives in DETECT (~line 327),
                       ;; not in this `or': DETECT no longer caches a VENDOR
                       ;; template as a false "explicit" value, so this slot
                       ;; is genuinely NIL unless the user actually asked for
                       ;; something (env var or --dwg), and the workdir-aware
                       ;; call below it — "a drawing of this run's own" — is
                       ;; reached for real instead of being dead code behind
                       ;; an always-non-nil cache. See DETECT's own comment
                       ;; for the full story (alfe-bricscad-automation-macos-
                       ;; reopens-welcome-page, 2026-09-12).
                       :template-path
                       (or (bricscad-backend-template-path backend)
                           (discover-bricscad-template
                            :executable-path
                            (bricscad-backend-executable-path backend)
                            ;; A drawing of this run's own, in this run's
                            ;; workdir -- see DISCOVER-BRICSCAD-TEMPLATE.
                            :workdir workdir)))
                  (log-debug "backend BRICSCAD: wrote launcher.applescript -> ~A" apl))))))
          (let* ((argv (alfe.plugin:run-hook
                        :launch-argv
                        (build-launch-argv backend protocol :mode mode :dwg dwg
                                           :attach-p (%attach-requested-p cli-options))
                        :variant variant :workdir workdir))
                 (launch-options (alfe.plugin:run-hook
                                  :launch-options
                                  (list :directory nil :environment nil)
                                  :variant variant :argv argv :workdir workdir))
                 ;; The launched process's console goes to FILES in the
                 ;; workdir, never to a pipe nobody reads while it runs: a
                 ;; full pipe blocks the writer for ever
                 ;; (alfe-accoreconsole-console-pipe-not-drained). Read back
                 ;; as UTF-8, falling back to ISO-8859-1.
                 (capture (make-console-capture workdir :external-format :utf-8))
                 (session (%make-bricscad-session
                          :backend backend
                          :workdir workdir
                          :console-capture capture
                          :request-timeout (and cli-options
                                                (alfe.cli:cli-options-timeout
                                                 cli-options))
                          :protocol-session protocol
                          :variant variant)))
            ;; A dedicated CI account: a previous job's leftover CAD first.
            (unless (%attach-requested-p cli-options)
              (alfe.backend.cad-common:dedicated-runner-preflight workdir))
            (log-verbose "backend BRICSCAD: launching: ~{~A~^ ~}" argv)
            (let ((process-info
                    (when launcher
                      (apply #'call-launcher launcher argv launch-options
                             :input :stream
                             (console-capture-launch-keys capture)))))
              (when process-info
                (log-debug "backend BRICSCAD: spawned, process-info-pid = ~A"
                           (ignore-errors (uiop:process-info-pid process-info))))
              (setf (bricscad-session-process-info session) process-info)
              ;; Batch: that process IS the CAD; its crash is attributed by
              ;; its PID, created after now (alfe-cad-crash-report-collection).
              (when (and process-info (windows-p) (eq variant :batch))
                (alfe.backend.cad-common:record-cad-launch workdir process-info))
              ;; Should the run have to be abandoned (the watchdog), this
              ;; ends what was just launched, as a failed start does.
              (alfe.backend:watchdog-note-emergency
               (lambda ()
                 (when process-info
                   (kill-engine-process process-info :grace 0
                                                     :timeout alfe.backend.cad-common::*cad-kill-wait*))
                 (when (and (windows-p) (eq variant :automation))
                   (alfe.backend.cad-common::end-created-com-cad workdir))
                 (when (%macos-automation-p session)
                   (alfe.backend.cad-common::end-launched-pid
                    (%macos-cad-process workdir "launched-cad-pid.txt")
                    :grace 0)))))
            ;; From here on the engine is spawned. If we exit abnormally
            ;; (e.g. READY-timeout signals below), the error unwinds past the
            ;; caller's SESSION binding, so its SHUTDOWN never runs and the
            ;; launched engine is orphaned -- the "BricsCAD left spinning
            ;; after the job" symptom. In batch mode process-info IS the
            ;; bricscad.exe, so terminate it ourselves on any abnormal exit;
            ;; on success it is left running and handed to the session for
            ;; the normal QUIT/shutdown path.
            (let ((started-ok nil))
              (unwind-protect
                  (progn
                    (when wait-for-ready
                      (alfe.backend:watchdog-phase :start ready-timeout)
                      (log-verbose "backend BRICSCAD: waiting for READY (timeout ~A s)"
                                   ready-timeout)
                      (multiple-value-bind (ok elapsed last)
                          (alfe.protocol.file:wait-for-status-prefix
                           protocol "READY" :timeout ready-timeout
                           ;; the bootstrap's published failure ends the wait
                           :fail-prefix "FAILED"
                           ;; A launcher that exits NON-ZERO before READY
                           ;; aborts the wait at once; one that exits 0 is a
                           ;; driver that finished its job (osascript after
                           ;; typing, cscript after SendCommand) and the wait
                           ;; continues. Without this the failure was silent:
                           ;; the whole timeout elapsed and the launcher's exit
                           ;; code and stderr — the actual diagnosis — were
                           ;; thrown away. See alfe-bricscad-automation-macos.
                           :alive-p
                           (let ((info (bricscad-session-process-info session)))
                             (when info
                               (lambda () (launcher-alive-or-clean-p info)))))
                        (cond
                          (ok
                           (log-verbose "backend BRICSCAD: READY after ~,2F s (status ~S)"
                                        elapsed last))
                          ((and last (eql 0 (search "FAILED" last)))
                           (error 'backend-bootstrap-error
                                  :backend :bricscad
                                  :code :bootstrap-failed-status
                                  :message (format nil "BricsCAD's bootstrap failed before READY (after ~,1F s): ~A"
                                                   elapsed last)
                                  :details (list :workdir workdir :last-status last)))
                          (t
                           (let ((failure (launcher-failure-details
                                           (bricscad-session-process-info session)
                                           :capture (bricscad-session-console-capture
                                                     session))))
                             (log-warn "backend BRICSCAD: READY ~:[timeout~;abort~] after ~,2F s; last status = ~S~@[ (~A)~]"
                                       failure elapsed last failure)
                             (error 'backend-bootstrap-error
                                    :backend :bricscad
                                    :code (if failure :launcher-failed :ready-timeout)
                                    :message
                                    (if failure
                                        (format nil
                                                "BricsCAD launch failed before READY: ~A (last status: ~S)."
                                                failure last)
                                        (format nil
                                                "BricsCAD did not reach READY within ~A s (last status: ~S~@[; ~A~])."
                                                ready-timeout last
                                                ;; LAST is passed so the phrase can
                                                ;; distinguish a CAD that never
                                                ;; started from one that stalled
                                                ;; later
                                                ;; (cad-runner-wedged-by-modal-dialog).
                                                (launcher-state-description
                                                 (bricscad-session-process-info session)
                                                 last)))
                                    :details (list :workdir workdir
                                                   :last-status last
                                                   :launcher-failure failure)))))))
                    (session-state-set session :ready)
                    (setq started-ok t)
                    session)
                (unless started-ok
                  (alfe.backend:watchdog-phase
                   :abort-start alfe.backend:*watchdog-teardown-bound*)
                  (let ((info (bricscad-session-process-info session)))
                    (when info
                      (ignore-errors
                        (log-warn "backend BRICSCAD: start aborted; terminating spawned engine (pid ~A)"
                                  (ignore-errors (uiop:process-info-pid info))))
                      (%kill-engine-process info))
                    ;; The bridge is gone; a CAD it CREATED is ended too
                    ;; (alfe-cad-lifecycle-rules, rule 3).
                    (when (and (windows-p)
                               (eq (bricscad-session-variant session) :automation))
                      (alfe.backend.cad-common::end-created-com-cad
                       (session-workdir session)))
                    (when (%macos-automation-p session)
                      (alfe.backend.cad-common::end-launched-pid
                       (%macos-cad-process (session-workdir session) "launched-cad-pid.txt")
                       :grace 0)))))))))
    (alfe.error:backend-error (probe)
      (error probe))
    (error (probe)
      (error 'backend-bootstrap-error
             :backend :bricscad
             :code :bootstrap-failed
             :message (format nil "BricsCAD start-engine failed: ~A" probe)
             :details (list :origin probe)))))

;;; --- EVAL-PLAN ----------------------------------------------------

(defmethod eval-plan ((session bricscad-session) plan)
  (session-state-set session :running)
  (let* ((explicit-timeout (session-request-timeout session))
         ;; --detached (alfe-detached-mode): the COM bridge shows the window
         ;; and runs ALFE-RESUME when the driver did not.
         (com-p (and (windows-p) (eq (bricscad-session-variant session) :automation)))
         (alfe.backend.cad-common:*detached-show-function*
           (and com-p #'alfe.backend.cad-common:com-detached-show))
         (alfe.backend.cad-common:*detached-resume-function*
           (and com-p #'alfe.backend.cad-common:com-detached-resume))
         (result (drive-protocol-actions
                  (bricscad-session-protocol-session session)
                  plan
                  ;; --timeout / $AUTOLISP_WAIT_SECS reaches the DONE wait.
                  ;; An explicit value is a hard cap (keep-alive off); the
                  ;; default keeps a RUNNING eval alive while BricsCAD lives
                  ;; (alfe-request-timeout-aborts-long-eval).
                  :request-timeout (or explicit-timeout 30)
                  :keep-alive-while-running (null explicit-timeout)
                  :defer-shutdown-p (and (windows-p)
                                         (eq (bricscad-session-variant session)
                                             :automation))
                  ;; --detached (alfe-detached-mode): in batch mode run.scr
                  ;; quits as soon as the loop returns.
                  :detach-refusal (unless (eq (bricscad-session-variant session) :automation)
                                    "--detached needs the automation mode: in batch mode the CAD's script quits as soon as the protocol loop is left.")
                  :process-info (bricscad-session-process-info session)
                  ;; macOS AppleScript: the launcher has exited; watch the CAD
                  :alive-fn (when (%macos-automation-p session)
                              (let ((cad (or (%macos-cad-process (session-workdir session)
                                                                 "launched-cad-pid.txt")
                                             (%macos-cad-process (session-workdir session)
                                                                 "attached-cad-pid.txt"))))
                                (when cad
                                  (lambda ()
                                    (alfe.backend.cad-common::launched-pid-alive-p cad))))))))
    (session-state-set session
                       (ecase (alfe.backend:eval-result-status result)
                         (:success :done)
                         (:failed  :done)
                         (:aborted :failed)))
    result))

;;; --- READ-OUTPUT / SEND-INPUT / REQUEST-CONTROL -------------------

(defmethod read-output ((session bricscad-session) &key timeout)
  (declare (ignore timeout))
  (let ((protocol (bricscad-session-protocol-session session)))
    (values (alfe.protocol.file:drain-stdout protocol)
            (alfe.protocol.file:drain-stderr protocol))))

(defmethod send-input ((session bricscad-session) text)
  (alfe.protocol.file:send-stdin
   (bricscad-session-protocol-session session) text))

(defmethod request-control ((session bricscad-session) command)
  (alfe.protocol.file:send-control
   (bricscad-session-protocol-session session) command)
  (case command
    (:ping       :pong)
    (:shutdown   :stopped)
    (:interrupt  :interrupted)))

;;; %KILL-ENGINE-PROCESS moved to backend-cad-common as KILL-ENGINE-PROCESS:
;;; the hazard it guards against (an unbounded wait-process on a GUI CAD
;;; that will not die) is not BricsCAD-specific, and AutoCAD had kept the
;;; unbounded `wait-process' this very code exists to avoid.
(defun %kill-engine-process (info &key (timeout 6) (grace 0))
  "Deprecated local name; see ALFE.BACKEND.CAD-COMMON:KILL-ENGINE-PROCESS."
  (kill-engine-process info :timeout timeout :grace grace))

(defmethod shutdown ((session bricscad-session) &key reason)
  (declare (ignore reason))
  (unless (eq (session-state session) :stopped)
    (let ((protocol (bricscad-session-protocol-session session))
          (info (bricscad-session-process-info session)))
      (unwind-protect
           (alfe.backend.cad-common::shutdown-cad-session
            :bricscad protocol info
            :workdir (session-workdir session)
            :com-p (and (windows-p)
                        (eq (bricscad-session-variant session) :automation))
            :launched-pid (when (%macos-automation-p session)
                            (%macos-cad-process (session-workdir session)
                                                "launched-cad-pid.txt"))
            ;; V27 keeps running after its script's QUIT; its window closes
            ;; it (alfe-bricscad-v27-quit-timeout)
            :frame-class "BricscadMainWindow")
        ;; Stopped whatever the shutdown signals: a second SHUTDOWN must
        ;; find nothing to do.
        (session-state-set session :stopped))))
  session)

;;; The CAD's own command-history log, which the bootstrap directs into the
;;; workdir's logs/ (--cad-log; ALFE.BACKEND.CAD-COMMON:COLLECT-CAD-LOG).
(defmethod alfe.backend:collect-crash-evidence ((backend bricscad-backend) workdir &key abnormal-p)
  ;; The evidence first, then what the CAD left behind (its crash reporter):
  ;; ending WerFault while it writes would truncate the dump.
  (prog1 (alfe.backend.cad-common:collect-cad-crash-evidence workdir :abnormal-p abnormal-p)
    (alfe.backend.cad-common:end-cad-leftovers workdir :abnormal-p abnormal-p)))

(defmethod alfe.backend:collect-engine-log ((backend bricscad-backend) workdir &key cli-options)
  (if workdir
      (alfe.backend.cad-common:collect-cad-log :bricscad workdir cli-options)
      (values '() :none)))

(defmethod cleanup-workdir ((backend bricscad-backend) workdir &key keep-p)
  (when workdir
    (remove-workdir workdir :keep-p keep-p))
  nil)

;;; --- registration -------------------------------------------------

(register-backend :bricscad (make-bricscad-backend :variant :auto))
