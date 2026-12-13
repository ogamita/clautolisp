;;;; autolisp-front-end/source/workdir.lisp
;;;;
;;;; Per-run WORKDIR helpers. The spec section "Variables
;;;; d'environnement" describes the workdir contract:
;;;;
;;;;   $AUTOLISP_WORKDIR or --workdir DIR overrides the auto-generated
;;;;   location; otherwise alfe builds a unique directory under
;;;;   $TMPDIR (or /tmp on POSIX, %TEMP% on Windows) named
;;;;   `alfe-<backend>-<pid>-<random>`. CAD backends additionally
;;;;   create a `protocol/` subdir for the file-IPC slots; the
;;;;   clautolisp backend only uses the directory for logs and
;;;;   --dry-run symmetry.
;;;;
;;;; Cleanup is driven by alfe.backend:cleanup-workdir, which respects
;;;; the $AUTOLISP_KEEP_WORKDIR escape hatch.

(defpackage #:alfe.workdir
  (:use #:cl)
  (:export #:default-workdir-root
           #:make-fresh-workdir
           #:ensure-subdir
           #:remove-workdir
           #:alfe-generated-workdir-name-p
           #:keep-workdir-env-set-p))

(in-package #:alfe.workdir)

(defun default-workdir-root ()
  "Return the directory under which fresh per-run workdirs are
created. Honors $TMPDIR / %TEMP% if set; otherwise falls back to
/tmp. The result always ends in a directory separator."
  (let ((env (or (uiop:getenv "TMPDIR")
                 (uiop:getenv "TEMP")
                 (uiop:getenv "TMP"))))
    (uiop:ensure-directory-pathname
     (or env "/tmp"))))

(defvar *tag-random-state* nil
  "A per-process random state used solely by RANDOM-TAG, seeded once
from a high-entropy source (MAKE-RANDOM-STATE T) on first use. Kept
separate from the global *RANDOM-STATE* so seeding the tag generator
never perturbs any other consumer of CL:RANDOM. NIL until initialised
by ENSURE-TAG-RANDOM-STATE.")

(defun ensure-tag-random-state ()
  "Return *TAG-RANDOM-STATE*, initialising it once per process from a
high-entropy seed. Without this the tag generator would start from the
implementation's fixed default state every process, so two runs (SBCL
or CCL) produced the SAME 6-char tag — see
issues/closed/workdir-random-tag-unseeded.issue."
  (or *tag-random-state*
      (setf *tag-random-state* (make-random-state t))))

(defun random-tag (&optional (length 6))
  "Six lowercase alphanumerics — enough to make collisions in a
single second statistically improbable for interactive use, short
enough to keep workdir names readable in logs. Drawn from a
process-seeded random state (ENSURE-TAG-RANDOM-STATE) so the tag
actually varies from run to run."
  (let ((alphabet "abcdefghijklmnopqrstuvwxyz0123456789")
        (state (ensure-tag-random-state)))
    (with-output-to-string (out)
      (dotimes (_ length)
        (write-char (char alphabet (random (length alphabet) state)) out)))))

(defun current-pid ()
  "Return the host process PID via the platform-specific helper.
UIOP does not expose a portable GETPID — every supported Lisp does,
but the symbol lives in an implementation package."
  #+sbcl (sb-posix:getpid)
  #+ccl  (ccl::getpid)
  #-(or sbcl ccl) 0)

(defun make-fresh-workdir (backend-name &key root)
  "Create a unique workdir for BACKEND-NAME (a keyword like
:clautolisp or :bricscad) under ROOT (defaults to DEFAULT-WORKDIR-ROOT).
The directory name is `alfe-<backend>-<pid>-<random>/`. Returns the
absolute pathname."
  (let* ((root-path (uiop:ensure-directory-pathname
                     (or root (default-workdir-root))))
         (pid (current-pid))
         (basename (format nil "alfe-~(~A~)-~D-~A"
                           backend-name pid (random-tag)))
         (path (uiop:ensure-directory-pathname
                (merge-pathnames basename root-path))))
    (ensure-directories-exist path)
    path))

(defun ensure-subdir (workdir name)
  "Ensure WORKDIR/NAME/ exists; return its pathname. NAME may contain
slashes (e.g. \"protocol/incoming\") to nest more than one level."
  (let ((subdir (uiop:ensure-directory-pathname
                 (merge-pathnames name workdir))))
    (ensure-directories-exist subdir)
    subdir))

(defun keep-workdir-env-set-p ()
  "True iff $AUTOLISP_KEEP_WORKDIR is set to a non-empty value.
Used by cleanup-workdir to skip the removal step when the user has
opted to inspect a run's artefacts after the fact."
  (let ((value (uiop:getenv "AUTOLISP_KEEP_WORKDIR")))
    (and value (plusp (length value)))))

(defun alfe-generated-workdir-name-p (workdir)
  "True iff WORKDIR's basename is one MAKE-FRESH-WORKDIR produced —
`alfe-<backend>-<pid>-<6 lowercase-alnum>' — i.e. ALFE created it and may
therefore remove it entirely. Any other name is treated as caller-supplied
and is NEVER tree-deleted (alfe-workdir-env-deletes-caller-directory). Keep
this in sync with MAKE-FRESH-WORKDIR's naming above."
  (let* ((name (car (last (pathname-directory
                           (uiop:ensure-directory-pathname workdir)))))
         (parts (and (stringp name) (uiop:split-string name :separator "-"))))
    (and parts
         (= 4 (length parts))
         (string= "alfe" (first parts))
         (plusp (length (second parts)))
         (plusp (length (third parts)))
         (every #'digit-char-p (third parts))               ; pid
         (= 6 (length (fourth parts)))                       ; random tag
         (every (lambda (c) (or (digit-char-p c) (char<= #\a c #\z)))
                (fourth parts)))))

(defparameter *workdir-removal-attempts* 15
  "How many times REMOVE-WORKDIR tries to delete a tree before giving up.
On Windows a file of the workdir can stay open for a moment after the CAD
exits: BricsCAD's crash-reporter child inherits the redirected
engine-console-stderr.txt and outlives it briefly, and every BricsCAD batch
run on PF5S26BT left its workdir behind (2026-12-13).")

(defparameter *workdir-removal-delay* 1
  "Seconds REMOVE-WORKDIR waits between two attempts.")

(defun %delete-tree-patiently (directory &optional (deleter #'uiop:delete-directory-tree))
  "DELETER (UIOP:DELETE-DIRECTORY-TREE) of DIRECTORY, retried while it fails,
up to *WORKDIR-REMOVAL-ATTEMPTS* times *WORKDIR-REMOVAL-DELAY* apart; the
last failure is signalled."
  (loop for attempt from 1
        do (handler-case
               (return
                 (funcall deleter directory :validate t :if-does-not-exist :ignore))
             (error (condition)
               (if (< attempt *workdir-removal-attempts*)
                   (sleep *workdir-removal-delay*)
                   (error condition))))))

(defun remove-workdir (workdir &key keep-p)
  "Remove WORKDIR's scratch unless KEEP-P or $AUTOLISP_KEEP_WORKDIR forbids
it. A workdir ALFE created (MAKE-FRESH-WORKDIR, see
ALFE-GENERATED-WORKDIR-NAME-P) is removed entirely. A CALLER-supplied workdir
(--workdir / $AUTOLISP_WORKDIR) is NEVER deleted — the caller may keep its own
artefacts there — so only alfe's own `protocol/' subdir is cleaned. No-op if
nothing exists."
  (when (or keep-p (keep-workdir-env-set-p))
    (return-from remove-workdir workdir))
  (cond
    ((alfe-generated-workdir-name-p workdir)
     (when (uiop:directory-exists-p workdir)
       (%delete-tree-patiently workdir)))
    (t
     ;; Caller-supplied directory: leave it and its contents alone; remove
     ;; only alfe's own protocol scratch inside it.
     (let ((protocol (uiop:ensure-directory-pathname
                      (merge-pathnames "protocol/"
                                       (uiop:ensure-directory-pathname workdir)))))
       (when (uiop:directory-exists-p protocol)
         (%delete-tree-patiently protocol)))))
  workdir)
