;;;; autolisp-front-end/tests/detached-tests.lisp
;;;;
;;;; alfe-detached-mode: --detached / --then / --detached-timeout /
;;;; --at-resume, the driver's client (--session --post / --result), and the
;;;; detached phase of DRIVE-PROTOCOL-ACTIONS against a real AutoLISP engine
;;;; (clautolisp hosting the emitted run-common.lsp; the CAD-side commands
;;;; are exercised in file-protocol-tests.lisp).

(in-package #:autolisp-front-end.tests)

(in-suite autolisp-front-end-suite)

;;; --- options and plan ------------------------------------------------------

(defun %detached-plan-kinds (&rest argv)
  (mapcar #'alfe.backend:action-kind
          (alfe.cli::plan-from-options (alfe.cli:parse-arguments argv))))

(test detached-plan-places-detach-after-start-up-actions
  "--detached: the start-up actions, :detach, the --at-resume forms, then the
usual :quit -- also before an explicit --quit."
  (is (equal '(:eval :detach :eval :quit)
             (%detached-plan-kinds "--bricscad" "--detached" "-x" "(a)"
                                   "--at-resume" "(b)")))
  (is (equal '(:eval :detach :quit)
             (%detached-plan-kinds "--bricscad" "--detached" "-x" "(a)" "--quit")))
  (is (equal '(:detach :quit)
             (%detached-plan-kinds "--bricscad" "--detached")))
  (let* ((options (alfe.cli:parse-arguments
                   '("--bricscad" "--detached" "--then" "drv.exe s.ahk"
                     "--detached-timeout" "3600")))
         (detach (find :detach (alfe.cli::plan-from-options options)
                       :key #'alfe.backend:action-kind)))
    (is (equal "drv.exe s.ahk" (getf (alfe.backend:action-payload detach) :then)))
    (is (eql 3600 (getf (alfe.backend:action-payload detach) :timeout)))))

(test detached-option-combinations-are-usage-errors
  (flet ((validate (&rest argv)
           (alfe.cli::validate-detached-options (alfe.cli:parse-arguments argv))))
    (signals cli-usage-error (validate "--then" "x"))
    (signals cli-usage-error (validate "--detached-timeout" "10"))
    (signals cli-usage-error (validate "--at-resume" "(f)"))
    (signals cli-usage-error (validate "--bricscad" "--detached" "-i"))
    (signals cli-usage-error (validate "--autocad" "--detached" "--mode" "batch"))
    (signals cli-usage-error (validate "--post" "-x" "(f)"))
    (signals cli-usage-error (validate "--result" "3"))
    (signals cli-usage-error (validate "--session" "/tmp/w"))
    (signals cli-usage-error (validate "--session" "/tmp/w" "--post" "--result" "2"))
    (signals cli-usage-error (validate "--session" "/tmp/w" "--post" "--wait" "2"))
    (is (null (validate "--bricscad" "--detached" "--then" "x" "--at-resume" "(f)")))
    (is (null (validate "--session" "/tmp/w" "--result" "2" "--wait" "5")))
    (signals cli-usage-error
      (alfe.cli::check-detached-options-for-backend
       (alfe.cli:parse-arguments '("--detached")) :clautolisp))
    (is (null (alfe.cli::check-detached-options-for-backend
               (alfe.cli:parse-arguments '("--detached")) :bricscad)))))

(test detached-exit-code-combines-the-driver-and-the-cad
  (let ((alfe.backend.cad-common::*detached-outcome* :resumed)
        (alfe.backend.cad-common::*detached-driver-exit-code* 3))
    (is (eql 3 (alfe.cli::%detached-exit-code 0)))
    (is (eql 1 (alfe.cli::%detached-exit-code 1))))
  (let ((alfe.backend.cad-common::*detached-outcome* :cad-died)
        (alfe.backend.cad-common::*detached-driver-exit-code* 0))
    (is (eql 69 (alfe.cli::%detached-exit-code 0)))))

;;; --- the driver's client ----------------------------------------------------

(defun %fake-detached-session (status)
  (let* ((workdir (make-test-workdir "detached-client"))
         (protocol (merge-pathnames "protocol/" workdir)))
    (ensure-directories-exist protocol)
    (alfe.protocol.file:write-atomic-file (merge-pathnames "status.txt" protocol)
                                          (format nil "~A~%" status))
    workdir))

(defun %run-alfe-captured (&rest argv)
  "(VALUES EXIT-CODE STDOUT STDERR) of alfe.cli:run on ARGV."
  (let ((out (make-string-output-stream))
        (err (make-string-output-stream)))
    (let ((code (let ((*standard-output* out) (*error-output* err))
                  (alfe.cli:run argv :version "test"))))
      (values code (get-output-stream-string out) (get-output-stream-string err)))))

(test detached-client-post-and-result
  "--post writes the forms to stdin.txt and prints their numbers, from the
DETACHED N status; a second post waits for ALFE-SERVE; --result N prints the
slice results.txt records for N and exits by its outcome."
  (let ((workdir (%fake-detached-session "DETACHED 4")))
    (unwind-protect
         (let ((dir (namestring workdir))
               (protocol (merge-pathnames "protocol/" workdir)))
           (multiple-value-bind (code out) (%run-alfe-captured "--session" dir "--post"
                                                              "-x" "(f 1)")
             (is (eql 0 code))
             (is (string= (format nil "5~%") out)))
           (is (string= (format nil "(f 1)~%")
                        (alfe.protocol.file:read-file-as-string
                         (merge-pathnames "stdin.txt" protocol))))
           ;; The slot is taken until ALFE-SERVE consumes it.
           (is (eql 75 (%run-alfe-captured "--session" dir "--post" "-x" "(g)")))
           ;; Not done yet.
           (is (eql 75 (%run-alfe-captured "--session" dir "--result" "5")))
           ;; What ALFE-SERVE leaves behind.
           (alfe.protocol.file:write-atomic-file (merge-pathnames "stdout.txt" protocol)
                                                 "earlier;forty-two")
           (alfe.protocol.file:write-atomic-file (merge-pathnames "stderr.txt" protocol)
                                                 "")
           (alfe.protocol.file:write-atomic-file (merge-pathnames "results.txt" protocol)
                                                 (format nil "5 OK 8 17 0 0~%6 FAIL 17 17 0 0~%"))
           (multiple-value-bind (code out) (%run-alfe-captured "--session" dir "--result" "5")
             (is (eql 0 code))
             (is (string= "forty-two" out)))
           (is (eql 1 (%run-alfe-captured "--session" dir "--result" "6"))))
      (delete-workdir workdir)))
  (let ((workdir (%fake-detached-session "READY 3")))
    (unwind-protect
         (is (eql 75 (%run-alfe-captured "--session" (namestring workdir) "--post" "-x" "(f)"))
             "a session alfe drives is not posted to")
      (delete-workdir workdir))))

;;; --- the detached phase against a hosted engine -----------------------------

(defun %call-with-hosted-detachable-engine (function)
  "Launch clautolisp-sbcl on the emitted run-common.lsp followed by the
stand-in GUI driver loop (file-protocol-tests.lisp), wait for READY, and call
FUNCTION with the protocol session and the workdir. Skipped (one passing
check) without the engine or on MS-Windows (the --then drivers are sh)."
  (let ((binary (clautolisp-engine-binary)))
    (if (or (not binary) (uiop:os-windows-p))
        (is (or (null binary) (uiop:os-windows-p)) "hosted detached test skipped")
        (let ((workdir (make-test-workdir "hosted-detached-alfe"))
              (engine nil))
          (unwind-protect
               (multiple-value-bind (session path)
                   (emit-run-common-with-real-runtime workdir)
                 (let ((driver (merge-pathnames "driver.lsp" workdir)))
                   (alfe.protocol.file:write-atomic-file driver *detached-test-driver-lsp*)
                   (set-environment-variable "TRUSTEDPATHS" (trustedpaths-spec workdir))
                   (setf engine (uiop:launch-program
                                 (hosted-engine-command binary "-norc" "-q"
                                       "-l" (namestring path)
                                       "-x" (format nil "(setq drv-trigger ~S)"
                                                    (namestring
                                                     (merge-pathnames "trigger.txt" workdir)))
                                       "-l" (namestring driver))
                                 :output nil :error-output nil))
                   (is (alfe.protocol.file:wait-for-status-prefix session "READY" :timeout 60))
                   (funcall function session workdir engine)))
            (when engine
              (ignore-errors
               (alfe.protocol.file:write-atomic-file
                (merge-pathnames "trigger.txt" workdir) "EXIT"))
              (sleep 0.5)
              (ignore-errors (uiop:terminate-process engine :urgent t))
              (ignore-errors (uiop:wait-process engine)))
            (delete-workdir workdir))))))

(defun %drive-detached-plan (session plan)
  (let ((*standard-output* (make-string-output-stream))
        (*error-output* (make-string-output-stream))
        (alfe.backend.cad-common::*detached-driver-exit-grace* 3))
    (alfe.backend.cad-common:drive-protocol-actions
     session plan :defer-shutdown-p t :request-timeout 30)))

(defparameter *detached-sh-driver*
  "test -n \"$ALFE_WORKDIR\" && test -f detached.txt || exit 3
printf '(princ (+ 40 2))\\n' > protocol/stdin.tmp && mv protocol/stdin.tmp protocol/stdin.txt
echo SERVE > trigger.tmp && mv trigger.tmp trigger.txt
while [ -e trigger.txt ]; do sleep 0.1; done
grep -q '^2 OK ' protocol/results.txt || exit 4
echo RESUME > trigger.tmp && mv trigger.tmp trigger.txt
exit 0"
  "A --then driver: posts a request, has the CAD serve it, checks the result
record, then has the CAD run ALFE-RESUME.")

(test detached-phase-driver-serves-then-resumes
  "The :DETACH action: DETACHED, detached.txt, the --then driver started in
the workdir with ALFE_* in its environment; its ALFE-SERVE round trip and
ALFE-RESUME; then the --at-resume form runs and the close contract ends the
session (RESTORED)."
  (%call-with-hosted-detachable-engine
   (lambda (session workdir engine)
     (declare (ignore engine))
     (let* ((script (merge-pathnames "drv.sh" workdir))
            (result (progn
                      (alfe.protocol.file:write-atomic-file script *detached-sh-driver*)
                      (%drive-detached-plan
                       session
                       (list (alfe.backend:action-eval "(setq x 10)")
                             (alfe.backend:action-detach
                              :then (format nil "sh ~A" (namestring script)))
                             (alfe.backend:action-eval "(princ (* 6 7 x))")
                             (alfe.backend:action-quit))))))
       (is (eq :success (alfe.backend:eval-result-status result))
           "got ~S: ~A" (alfe.backend:eval-result-status result)
           (alfe.backend:eval-result-error-output result))
       (is (eq :resumed alfe.backend.cad-common::*detached-outcome*))
       (is (search "420" (alfe.backend:eval-result-output result)))
       (let ((handover (alfe.protocol.file:read-file-as-string
                        (merge-pathnames "detached.txt" workdir))))
         (is (search "WORKDIR=" handover))
         (is (search "STATUS_FILE=" handover)))
       ;; The at-resume form was request 3: 1 the start-up, 2 the served one.
       (is (search "DONE 3" (alfe.protocol.file:read-current-status session)))
       (is (alfe.protocol.file::prepare-cad-shutdown session :timeout 30))
       ;; The driver may end before or after alfe sees the session resumed.
       (alfe.backend.cad-common:finish-detached-driver)
       (is (eql 0 alfe.backend.cad-common::*detached-driver-exit-code*))))))

(test detached-phase-driver-exits-without-resume
  "A driver that exits without ALFE-RESUME: alfe resumes the session itself
through *DETACHED-RESUME-FUNCTION* (the backend's SendCommand), runs the
--at-resume form, and the driver's exit code is recorded. Without such a
function the session is left detached, the plan fails, and the close
contract still goes through."
  (%call-with-hosted-detachable-engine
   (lambda (session workdir engine)
     (declare (ignore engine))
     (let* ((alfe.backend.cad-common:*detached-resume-function*
              (lambda (protocol-session)
                (declare (ignore protocol-session))
                (alfe.protocol.file:write-atomic-file
                 (merge-pathnames "trigger.txt" workdir) "RESUME")))
            (result (%drive-detached-plan
                     session
                     (list (alfe.backend:action-detach :then "sh -c 'exit 3'")
                           (alfe.backend:action-eval "(princ \"at-resume\")")
                           (alfe.backend:action-quit)))))
       (is (eq :success (alfe.backend:eval-result-status result)))
       (is (eq :driver-exited alfe.backend.cad-common::*detached-outcome*))
       (is (eql 3 alfe.backend.cad-common::*detached-driver-exit-code*))
       (is (search "at-resume" (alfe.backend:eval-result-output result)))
       (is (alfe.protocol.file::prepare-cad-shutdown session :timeout 30)))))
  (%call-with-hosted-detachable-engine
   (lambda (session workdir engine)
     (declare (ignore workdir engine))
     (let* ((alfe.backend.cad-common:*detached-resume-function* nil)
            (result (%drive-detached-plan
                     session
                     (list (alfe.backend:action-detach :then "sh -c 'exit 0'")
                           (alfe.backend:action-eval "(princ \"never\")")
                           (alfe.backend:action-quit)))))
       (is (eq :failed (alfe.backend:eval-result-status result)))
       (is (eq :not-resumed alfe.backend.cad-common::*detached-outcome*))
       (is (not (search "never" (alfe.backend:eval-result-output result))))
       (is (uiop:string-prefix-p "DETACHED" (alfe.protocol.file:read-current-status session)))
       ;; Nothing to restore: the session restored itself when it detached.
       (is (alfe.protocol.file::prepare-cad-shutdown session :timeout 5))))))

(test detached-phase-timeout
  "--detached-timeout with no driver and no ALFE-RESUME: the phase ends on
the timeout and the run is aborted (EX_TEMPFAIL)."
  (%call-with-hosted-detachable-engine
   (lambda (session workdir engine)
     (declare (ignore workdir engine))
     (let* ((alfe.backend.cad-common:*detached-resume-function* nil)
            (result (%drive-detached-plan
                     session
                     (list (alfe.backend:action-detach :timeout 1)
                           (alfe.backend:action-quit)))))
       (is (eq :aborted (alfe.backend:eval-result-status result)))
       (is (eq :timeout alfe.backend.cad-common::*detached-outcome*))))))

;;; --- the COM bridge's command channel ---------------------------------------

(test detached-com-bridge-command-channel
  "SHOW / RESUME go to the bridge through bridge-command.request and come back
in bridge-command.result; SHOW's window handle lands in cad-hwnd.txt, which
detached.txt then carries. The VBScript wait loop handles both verbs."
  (let ((workdir (make-test-workdir "bridge-command")))
    (unwind-protect
         (let* ((request (merge-pathnames "bridge-command.request" workdir))
                (result (merge-pathnames "bridge-command.result" workdir))
                (bridge (bt:make-thread
                         (lambda ()
                           (loop repeat 200
                                 until (probe-file request)
                                 do (sleep 0.05))
                           (let ((verb (alfe.protocol.file:read-file-as-string request)))
                             (delete-file request)
                             (alfe.protocol.file:write-atomic-file
                              result (format nil "verb=~A~%error=0~%hwnd=4242~%end=1~%" verb))))))
                (session (alfe.protocol.file:init-session workdir)))
           (let ((answer (alfe.backend.cad-common:com-detached-show session)))
             (bt:join-thread bridge)
             (is (equal "SHOW" (cdr (assoc "verb" answer :test #'string=))))
             (is (string= (format nil "4242~%")
                          (alfe.protocol.file:read-file-as-string
                           (merge-pathnames "cad-hwnd.txt" workdir))))
             (is (search "CAD_HWND=4242"
                         (alfe.protocol.file:read-file-as-string
                          (alfe.backend.cad-common::write-detached-handover session))))
             (is (not (probe-file result)))))
      (delete-workdir workdir)))
  (let ((vbs alfe.backend.cad-common::*owned-com-wait-vbs*))
    (is (search "If lifeVerb = \"SHOW\" Then" vbs))
    (is (search "app.WindowState = 3" vbs))
    (is (search "lifeCmdDoc.SendCommand \"ALFE-RESUME \"" vbs)))
  (is (search "bridge-command.request" alfe.backend.cad-common::*owned-com-capture-vbs*)))

(test bricscad-com-bridge-starts-the-selected-version
  "The BricsCAD COM bridge creates the selected version's own ProgID: the
unversioned one starts whichever version registered last (CurVer 25.0 on a
host with V25 and V27), whatever --cad chose."
  (let ((progid 'alfe.backend.bricscad::bricscad-com-progid))
    (is (string= "BricscadApp.AcadApplication.27.0"
                 (funcall progid "C:/Program Files/Bricsys/BricsCAD V27 en_US/bricscad.exe")))
    (is (string= "BricscadApp.AcadApplication.25.0"
                 (funcall progid "C:/Program Files/Bricsys/BricsCAD V25 fr_FR/bricscad.exe")))
    (is (string= "BricscadApp.AcadApplication" (funcall progid nil))))
  (let ((template alfe.backend.bricscad::*bridge-bricscad-vbs-template*))
    (is (search "Set app = CreateObject(\"${PROGID}\")" template))
    (is (search "GetObject(, \"BricscadApp.AcadApplication\")" template))))
