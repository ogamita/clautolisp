(in-package #:autolisp-front-end.tests)

(in-suite autolisp-front-end-suite)

;;;; FiveAM tests for alfe.protocol.file (Phase 2).
;;;;
;;;; The acceptance criteria from
;;;; ../../issues/closed/alfe-file-protocol.issue:
;;;;
;;;;   - session bring-up produces the protocol/ layout the spec
;;;;     documents (filenames, initial contents).
;;;;   - a mock CAD test scripts the full lifecycle
;;;;     (BOOTING → READY 0 → RUNNING 1 → DONE 1 OK → STOPPING →
;;;;     STOPPED) and asserts every transition.
;;;;   - atomic-write tests do not flake under load.
;;;;   - line-to-form reader produces a balanced form for the spec's
;;;;     "Cas d'usage visés".
;;;;
;;;; Threading: we use bordeaux-threads to drive the mock CAD in a
;;;; background thread, and to scale the atomic-write contention test
;;;; up to N concurrent writers. bordeaux-threads is in the test
;;;; system's :depends-on so the package is loaded before these tests
;;;; are read.

;;; --- helpers --------------------------------------------------------

(defun make-test-workdir (prefix)
  "Construct a fresh per-test workdir under the system temp dir.
Tests clean up after themselves via DELETE-WORKDIR; we deliberately
keep the workdir on test failure to ease debugging."
  (let* ((stem (format nil "alfe-protocol-~A-~D-~D/"
                       prefix (alfe.workdir::current-pid) (random 1000000)))
         (path (merge-pathnames stem (uiop:temporary-directory))))
    (ensure-directories-exist path)
    path))

(defun delete-workdir (workdir &key (tries 20) (delay 1/4)
                                 (delete (lambda ()
                                           (uiop:delete-directory-tree
                                            workdir :validate t
                                            :if-does-not-exist :ignore))))
  "Delete WORKDIR. Windows refuses to delete a file that another process has
open, as the log of a CAD that is just ending: call DELETE up to TRIES times,
DELAY seconds apart, then leave WORKDIR there and say so. This is the cleanup
of a test, not what it tests. Returns true when WORKDIR is gone."
  (loop for try from 1
        while (uiop:directory-exists-p workdir)
        do (handler-case (funcall delete)
             (error (condition)
               (when (>= try tries)
                 (format t "~&; ~A is left there: ~A~%" workdir condition)
                 (return nil))
               (sleep delay)))
        finally (return t)))

(test a-workdir-with-an-open-file-does-not-fail-its-test
  (let ((workdir (make-test-workdir "open-file"))
        (calls 0))
    (flet ((delete-after (count)
             "Deletes WORKDIR once it was refused COUNT times."
             (lambda ()
               (when (<= (incf calls) count) (error "in use"))
               (uiop:delete-directory-tree workdir :validate t))))
      (let ((said (with-output-to-string (*standard-output*)
                    (is (null (delete-workdir workdir :tries 3 :delay 0
                                                      :delete (delete-after 5)))))))
        (is (= 3 calls))
        (is (search "in use" said))
        (is (uiop:directory-exists-p workdir)))
      (is (eq t (delete-workdir workdir :tries 5 :delay 0 :delete (delete-after 5))))
      (is (= 6 calls))
      (is (not (uiop:directory-exists-p workdir)))
      (is (eq t (delete-workdir workdir))))))

;;; --- session bring-up ----------------------------------------------

(test protocol-init-session-creates-layout
  "INIT-SESSION lays down WORKDIR/protocol/ with the spec's slot
inventory; stdout.txt and stderr.txt are pre-created (empty), the
other channels are absent until a publication happens, and
status.txt opens with `BOOTING`."
  (let ((workdir (make-test-workdir "init")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (is (uiop:directory-exists-p
               (alfe.protocol.file:protocol-session-protocol-dir session)))
          (is (probe-file
               (alfe.protocol.file:protocol-session-status-path session)))
          (is (probe-file
               (alfe.protocol.file:protocol-session-stdout-path session)))
          (is (probe-file
               (alfe.protocol.file:protocol-session-stderr-path session)))
          ;; stdin and control are absent until first publication.
          (is (not (probe-file
                    (alfe.protocol.file:protocol-session-stdin-path session))))
          (is (not (probe-file
                    (alfe.protocol.file:protocol-session-control-path session))))
          (is (string= "BOOTING"
                       (alfe.protocol.file:read-current-status session))))
      (delete-workdir workdir))))

(test protocol-init-session-clears-a-used-workdir
  "A workdir used before keeps nothing of its last session: its SHUTDOWN in
control.txt made the next CAD stop before READY, every second run
(alfe-reused-workdir-stale-control)."
  (let ((workdir (make-test-workdir "reused")))
    (unwind-protect
        (let* ((old (alfe.protocol.file:init-session workdir))
               (paths (list (alfe.protocol.file:protocol-session-control-path old)
                            (alfe.protocol.file:protocol-session-stdin-path old)
                            (merge-pathnames
                             "results.txt"
                             (alfe.protocol.file:protocol-session-protocol-dir old))))
               (stdout (alfe.protocol.file:protocol-session-stdout-path old)))
          (dolist (path (cons stdout paths))
            (%write-lsp path (format nil "SHUTDOWN~%")))
          (let ((new (alfe.protocol.file:init-session workdir)))
            (dolist (path paths)
              (is (not (probe-file path)) "~A is still there" path))
            (is (zerop (with-open-file (in stdout) (file-length in))))
            (is (string= "BOOTING" (alfe.protocol.file:read-current-status new)))))
      (delete-workdir workdir))))

;;; --- vendored runtime LSP integrity ---------------------------------

(defun %count-chars (path char)
  (let ((count 0))
    (with-open-file (in path :element-type 'character
                             :external-format :utf-8)
      (loop for ch = (read-char in nil :eof)
            until (eq ch :eof)
            when (eql ch char) do (incf count)))
    count))

(test vendored-runtime-lsp-paren-balance
  "The vendored autolisp-remote-io.lsp + autolisp-bootstrap.lsp are
loaded verbatim into the CAD; an unmatched paren in either file
makes BricsCAD's LOAD bail out with `extra right parenthesis on
input' or `unexpected end of input', cascading into
`server-loop CAUGHT error' at the protocol level. A previous edit
to the runtime's success branch (DONE N OK fix) shipped with an
extra trailing `)' and broke the production run; this test pins the
invariant so it doesn't happen again."
  (dolist (basename '("autolisp-remote-io.lsp" "autolisp-bootstrap.lsp"))
    (let* ((path (asdf:system-relative-pathname
                  "autolisp-front-end/backend-cad-common"
                  (concatenate 'string "source/runtime/" basename)))
           (opens (%count-chars path #\())
           (closes (%count-chars path #\))))
      (is (= opens closes)
          "vendored ~A: ~D opens vs ~D closes (delta ~D)"
          basename opens closes (- opens closes)))))

;;; --- atomic write --------------------------------------------------

(test protocol-write-atomic-file-roundtrips
  "A bare WRITE-ATOMIC-FILE call leaves the target file with the
written content plus a trailing newline (default policy)."
  (let* ((workdir (make-test-workdir "atomic"))
         (target (merge-pathnames "value.txt" workdir)))
    (unwind-protect
        (progn
          (alfe.protocol.file:write-atomic-file target "hello")
          (is (string= (format nil "hello~%")
                       (alfe.protocol.file:read-file-as-string target))))
      (delete-workdir workdir))))

(test protocol-read-file-as-string-missing-is-empty
  "A never-written channel reads as the empty string (the protocol's
'not published yet' signal), not an error."
  (let ((workdir (make-test-workdir "read-missing")))
    (unwind-protect
        (is (string= "" (alfe.protocol.file:read-file-as-string
                         (merge-pathnames "never.txt" workdir))))
      (delete-workdir workdir))))

(test protocol-read-file-as-string-degrades-on-open-error
  "A transient open failure — on Windows the ACCESS-DENIED / sharing
violation that the delete-target+rename window can raise — must degrade
gracefully, never escape as an unhandled error to abort the caller. We
provoke a FILE-ERROR portably by reading a *directory* path; the result
must simply be a string (empty), with no error propagating."
  (let ((workdir (make-test-workdir "read-open-error")))
    (unwind-protect
        (is (stringp (alfe.protocol.file:read-file-as-string workdir)))
      (delete-workdir workdir))))

(test protocol-write-atomic-file-overwrites
  "Repeated writes through WRITE-ATOMIC-FILE leave only the latest
content visible; the temp file is renamed atomically each time."
  (let* ((workdir (make-test-workdir "atomic-overwrite"))
         (target (merge-pathnames "value.txt" workdir)))
    (unwind-protect
        (progn
          (alfe.protocol.file:write-atomic-file target "first")
          (alfe.protocol.file:write-atomic-file target "second")
          (alfe.protocol.file:write-atomic-file target "third")
          (is (string= (format nil "third~%")
                       (alfe.protocol.file:read-file-as-string target))))
      (delete-workdir workdir))))

(test protocol-write-atomic-file-to-a-reader-that-deletes-the-file-at-once
  "The file can be gone as soon as it is renamed: the reader takes it and deletes
it. It was written all the same, and that is no error."
  (let* ((workdir (make-test-workdir "atomic-taken"))
         (target (merge-pathnames "value.txt" workdir))
         (stop nil)
         (reader (bordeaux-threads:make-thread
                  (lambda ()
                    (loop until stop do (ignore-errors (delete-file target)))))))
    (unwind-protect
         (is (null (loop repeat 1000
                         thereis (handler-case
                                     (progn (alfe.protocol.file:write-atomic-file
                                             target "taken")
                                            nil)
                                   (error (condition)
                                     (princ-to-string condition))))))
      (setf stop t)
      (bordeaux-threads:join-thread reader)
      (delete-workdir workdir))))

(test protocol-write-atomic-file-gives-up-loudly-and-cleans-its-temp
  "The overwriting rename is retried, because on Windows it fails transiently
while the other party still has the target open
(mock-cad-protocol-tests-flake-on-native-windows). The retry must be BOUNDED:
a target that can never be replaced -- here a DIRECTORY of that name -- must
still signal, after its attempts, and leave no temp file behind. A retry loop
that swallowed the error, or looped forever, is the regression this catches;
the transient itself cannot be arranged off Windows."
  (let* ((workdir (make-test-workdir "atomic-give-up"))
         (target (merge-pathnames "value.txt" workdir))
         (started (get-internal-real-time)))
    (unwind-protect
        (progn
          (ensure-directories-exist (uiop:ensure-directory-pathname target))
          (signals error (alfe.protocol.file:write-atomic-file target "never"))
          (is (< (/ (- (get-internal-real-time) started)
                    internal-time-units-per-second)
                 60)
              "the retry must be bounded")
          (let ((temps (remove-if-not (lambda (path)
                                        (search ".tmp." (file-namestring path)))
                                      (uiop:directory-files workdir))))
            (is (null temps)
                "no temp file may be left behind; found ~S" temps)))
      (delete-workdir workdir))))

(define-condition %serious-but-not-an-error (serious-condition) ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (write-string "deliberate serious condition, not an ERROR" stream)))
  (:documentation "A condition that is SERIOUS but not an ERROR, for proving the
thread guard catches the class that HANDLER-CASE on ERROR misses."))

(defun %call-in-guarded-thread (label thunk record)
  "Run THUNK so that nothing it signals can block the process, recording the
condition through RECORD (a function of LABEL and the condition).

TWO guards, because they cover different things and this test suite has been
stalled by both:

- HANDLER-CASE on SERIOUS-CONDITION, not on ERROR. This is the load-bearing
  one: a condition can be serious without being an error, and then a handler
  for ERROR does not see it at all. Same class as the aldo-companion defect,
  where a quit condition was a SERIOUS-CONDITION on purpose and left the thread
  through an ERROR-only handler.
- *DEBUGGER-HOOK*, for a condition that reaches the debugger by some path a
  handler does not cover. MEASURED LIMIT, recorded because the first version of
  this claimed more than it delivers: under SBCL's `--disable-debugger' -- which
  is how this suite runs -- INVOKE-DEBUGGER goes through
  SB-EXT:*INVOKE-DEBUGGER-HOOK*, which runs BEFORE *DEBUGGER-HOOK* and quits the
  process, so the binding below never sees it. It is kept for the
  implementations and configurations where debugger entry does honour it (CCL,
  the host that BLOCKS rather than quitting), not because it is a portable
  shield. Nothing in the code under test calls INVOKE-DEBUGGER or BREAK; the
  conditions that actually arrive here are signalled by file operations, and the
  handler above is what catches those.

Why it matters HERE rather than in principle: under CCL an unhandled condition
in a thread enters the debugger, and a debugger with no terminal to talk to
blocks -- 'requires access to Shared Terminal Input'. That is a process sitting
at 0 % CPU producing nothing, which is exactly the reported shape of
ccl-protocol-write-atomic-file-contention-hangs, and of job 14519641143 before
it. On SBCL the same condition is merely dropped, so this is invisible on the
host most runs happen on."
  (catch '%guarded-thread-exit
    (let ((*debugger-hook*
            (lambda (condition hook)
              (declare (ignore hook))
              (funcall record label condition)
              ;; Unwind instead of returning: a hook that returns normally
              ;; lets the implementation carry on into the very terminal
              ;; prompt this exists to avoid. A THROW to our own tag needs no
              ;; thread primitive and behaves the same on both hosts.
              (throw '%guarded-thread-exit nil))))
      (handler-case (funcall thunk)
        (serious-condition (condition) (funcall record label condition))))))

(defparameter +contention-deadline+ 120
  "Seconds the contention test waits for its 17 threads before giving up on
them. Generous next to the ~2 s the race takes on a healthy host, and finite
because the alternative was measured: under the macOS/Rosetta CCL the suite sat
at 0 % CPU for over ten minutes inside this test and reported nothing
(ccl-protocol-write-atomic-file-contention-hangs).")

(defun %join-threads-or-name-the-stuck (threads)
  "Join THREADS, giving up after +CONTENTION-DEADLINE+ seconds. Returns NIL
when all of them finished, else the NAMES of those still running — which the
caller turns into a failure. The stragglers are destroyed, so one wedged thread
cannot hold the rest of the suite hostage.

BORDEAUX-THREADS 0.9 has no portable join-with-timeout, hence the poll: it
costs nothing next to a stall that produces no evidence at all."
  (let ((deadline (+ (get-internal-real-time)
                     (* +contention-deadline+ internal-time-units-per-second))))
    (loop
      (let ((alive (remove-if-not #'bordeaux-threads:thread-alive-p threads)))
        (cond ((null alive) (return nil))
              ((> (get-internal-real-time) deadline)
               (let ((names (mapcar #'bordeaux-threads:thread-name alive)))
                 (dolist (thread alive)
                   (ignore-errors (bordeaux-threads:destroy-thread thread)))
                 ;; DESTROY-THREAD is asynchronous -- it asks, it does not
                 ;; wait -- so give the victims a moment to actually go, or
                 ;; the caller sees them still alive and the next test
                 ;; inherits them. Measured: the first run of the watchdog's
                 ;; own test failed on exactly this.
                 (let ((gone (+ (get-internal-real-time)
                                (* 5 internal-time-units-per-second))))
                   (loop while (and (some #'bordeaux-threads:thread-alive-p alive)
                                    (< (get-internal-real-time) gone))
                         do (sleep 0.05)))
                 (return names)))
              (t (sleep 0.05)))))))

(test protocol-contention-watchdog-names-a-thread-that-will-not-finish
  "The bounded join must actually FIRE, and name the thread: a watchdog never
seen doing its job is worth nothing, and this one exists because a stall
reported nothing at all under the macOS/Rosetta CCL."
  (let ((+contention-deadline+ 1))                ; special: rebinding works
    (let* ((keep-going t)
           (slow (bordeaux-threads:make-thread
                  (lambda () (loop while keep-going do (sleep 0.05)))
                  :name "deliberately-slow"))
           (stuck (%join-threads-or-name-the-stuck (list slow))))
      (setf keep-going nil)
      (is (equal '("deliberately-slow") stuck))
      ;; and it did not leave the thread behind
      (is (not (bordeaux-threads:thread-alive-p slow))))))

(test thread-guard-catches-the-class-an-error-handler-misses
  "The premise, pinned: a condition can be SERIOUS without being an ERROR, and
then a handler for ERROR does not see it. Both thread bodies in the contention
test used to guard with HANDLER-CASE on ERROR, which is why this matters --
under CCL the condition would reach the debugger, and a debugger with no
terminal blocks the process at 0 % CPU
(ccl-protocol-write-atomic-file-contention-hangs)."
  (is (typep (make-condition '%serious-but-not-an-error) 'serious-condition)
      "the fixture must be serious, or it proves nothing")
  (is (not (typep (make-condition '%serious-but-not-an-error) 'error))
      "and must NOT be an error, which is the whole point")
  ;; An ERROR-only handler lets it straight through. Demonstrated rather than
  ;; asserted in prose: this is the behaviour the old guard relied on.
  (is (eq :escaped
          (block probe
            (handler-bind ((serious-condition (lambda (c)
                                                (declare (ignore c))
                                                (return-from probe :escaped))))
              (handler-case (error '%serious-but-not-an-error)
                (error () :caught-by-error-handler)))))
      "an ERROR handler must be shown NOT to catch it")
  ;; The guard does catch it, and control returns normally.
  (let ((seen nil))
    (%call-in-guarded-thread "victim"
                             (lambda () (error '%serious-but-not-an-error))
                             (lambda (label condition)
                               (setf seen (list label (princ-to-string condition)))))
    (is (equal "victim" (first seen))
        "the guard must record the condition under its label; got ~S" seen)
    (is (search "not an ERROR" (second seen))
        "and keep the condition's own report; got ~S" seen)))

(test thread-guard-records-a-condition-from-inside-a-thread
  "The guard where it is actually used: in a spawned thread, whose unhandled
conditions are what stalled this suite. SBCL merely drops them, CCL takes the
condition to a debugger that has no terminal and blocks at 0 % CPU
(ccl-protocol-write-atomic-file-contention-hangs) -- so the assertion is that
the condition comes back as DATA, on both hosts, and the thread finishes."
  (let ((seen nil)
        (mutex (bordeaux-threads:make-lock)))
    (let ((thread (bordeaux-threads:make-thread
                   (lambda ()
                     (%call-in-guarded-thread
                      "in-thread"
                      (lambda () (error '%serious-but-not-an-error))
                      (lambda (label condition)
                        (bordeaux-threads:with-lock-held (mutex)
                          (setf seen (list label (princ-to-string condition)))))))
                   :name "guarded-victim")))
      (is (null (%join-threads-or-name-the-stuck (list thread)))
          "the guarded thread must finish, not stall")
      (is (equal "in-thread" (first seen))
          "and its condition must arrive as data; got ~S" seen))))

(defun %x86-ccl-under-rosetta-p ()
  "True when this is the x86-64 CCL running translated by Rosetta 2 on an
Apple-silicon Mac. Asked of the MACHINE (hw.optional.arm64 = 1), not of a
child process: a child sysctl runs native and reports itself untranslated."
  #+(and ccl darwin x86-64)
  (ignore-errors
   (string= "1" (string-trim '(#\Space #\Newline #\Return)
                             (uiop:run-program '("sysctl" "-n" "hw.optional.arm64")
                                               :output :string
                                               :ignore-error-status t))))
  #-(and ccl darwin x86-64) nil)

(test protocol-write-atomic-file-contention
  "N=16 concurrent writers publishing distinct integers all complete
without errors; the final file content is one of the published
values (atomic rename = last-write-wins, never a torn read). The
test asserts that EVERY observation during the race read a fully-
formed value, never a partial one."
  (if (uiop:os-windows-p)
      ;; write-atomic-file's overwriting rename is NON-ATOMIC on Windows:
      ;; uiop:rename-file-overwriting-target does (delete-file-if-exists target)
      ;; then rename -- two syscalls, UIOP itself comments "not atomic" -- so a
      ;; concurrent-multi-writer race transiently loses the target and a reader
      ;; can see it missing. Real usage is single-writer-per-file across
      ;; separate processes, so this never happens live (BricsCAD Windows is
      ;; green). Skip the artificial stress on Windows; keep it on Linux/macOS
      ;; where UIOP uses a bare atomic rename(2). Record a passing note with
      ;; PASS -- FiveAM's IS needs a list predicate form, so `(is t ...)' is a
      ;; compile-time error ("Argument to IS must be a list, not T"). See
      ;; write-atomic-file-concurrent-rename-macos-windows.issue.
      (pass "skipped on Windows: write-atomic-file rename is non-atomic (UIOP delete+rename); single-writer usage unaffected")
  ;; The x86 CCL under Rosetta 2 FREEZES -- the whole process, 0 % CPU,
  ;; the 120 s watchdog below included -- on this test's 17 allocating
  ;; threads (measured: test:alfe:ccl:macos job 16967831196, killed by the
  ;; Makefile's TEST_TIMEOUT; ccl-protocol-write-atomic-file-contention-hangs).
  ;; Every loop in write-atomic-file is bounded and native CCL passes (the
  ;; Linux test:alfe:ccl lane), so it is the emulated runtime, not alfe:
  ;; skip only there, with the reason, as on Windows.
  (if (%x86-ccl-under-rosetta-p)
      (pass "skipped on x86 CCL under Rosetta 2: the emulated runtime freezes under this many threads (ccl-protocol-write-atomic-file-contention-hangs); native CCL runs it")
  (let* ((workdir (make-test-workdir "contention"))
         (target (merge-pathnames "value.txt" workdir))
         (n-writers 16)
         (writes-per-writer 50)
         (allowed-values (loop for i below (* n-writers writes-per-writer)
                               collect (format nil "value-~D" i)))
         (observed-corruptions nil)
         (thread-errors nil)
         (mutex (bordeaux-threads:make-lock)))
    (flet ((record-thread-error (label condition)
             ;; Mutex-guarded so 16 writers' caught errors don't
             ;; clobber each other on push.
             (bordeaux-threads:with-lock-held (mutex)
               (push (list :label label :error (format nil "~A" condition))
                     thread-errors))))
      (unwind-protect
        (let (threads)
          ;; Pre-fill so the reader doesn't see a missing file.
          (alfe.protocol.file:write-atomic-file target "seed")
          ;; Reader thread: continuously read the target and verify
          ;; it's one of the allowed values (or "seed", or "value-..."
          ;; with trailing newline). Any other shape is corruption.
          ;;
          ;; The HANDLER-CASE wrapping the body is the
          ;; non-interactive-CCL guard: on SBCL an uncaught thread
          ;; condition is just dropped, but CCL prompts on the
          ;; nonexistent terminal ('requires access to Shared
          ;; Terminal Input … Type (:y N)' — Job 14519641143 hung
          ;; on this for ~15 minutes). Catch and record instead.
          (let ((reader
                  (bordeaux-threads:make-thread
                   (lambda ()
                     (%call-in-guarded-thread
                      "reader"
                      (lambda ()
                        (loop for ch from 0 below 1000
                              for content = (alfe.protocol.file:read-file-as-string target)
                              do (let ((trimmed (string-right-trim
                                                 '(#\Newline #\Space) content)))
                                   (unless (or (string= trimmed "seed")
                                               (and (> (length trimmed) 6)
                                                    (string= "value-" trimmed
                                                             :end2 6)))
                                     (bordeaux-threads:with-lock-held (mutex)
                                       (push (list :corruption-at ch :content trimmed)
                                             observed-corruptions))))))
                      #'record-thread-error))
                   :name "atomic-write-reader")))
            (dotimes (writer-id n-writers)
              ;; Bind WRITER-ID afresh per iteration. DOTIMES under
              ;; SBCL reuses the same variable cell across iterations;
              ;; without this LET, every spawned thread closes over the
              ;; *final* value of writer-id (n-writers), so the test
              ;; ends up publishing values outside the expected range.
              (let ((id writer-id))
                (push
                 (bordeaux-threads:make-thread
                  (lambda ()
                    (%call-in-guarded-thread
                     (format nil "writer-~D" id)
                     (lambda ()
                       (dotimes (n writes-per-writer)
                         (alfe.protocol.file:write-atomic-file
                          target
                          (format nil "value-~D"
                                  (+ (* id writes-per-writer) n)))))
                     #'record-thread-error))
                  :name (format nil "atomic-writer-~D" id))
                 threads)))
            ;; BOUNDED join, never a bare one: on the macOS/Rosetta CCL this
            ;; test stopped making progress at 0 % CPU for over ten minutes
            ;; and the whole `make test-ccl' with it, reporting nothing at
            ;; all (ccl-protocol-write-atomic-file-contention-hangs). A
            ;; stall must become a FAILURE THAT NAMES THE STUCK THREADS --
            ;; that is the one piece of evidence the box could not give.
            (let ((stuck (%join-threads-or-name-the-stuck
                          (cons reader threads))))
              (is (null stuck)
                  "Threads still running after ~D s: ~S" +contention-deadline+
                  stuck))
            (is (null thread-errors)
                "Threads raised uncaught errors: ~S" thread-errors)
            (is (null observed-corruptions)
                "Saw torn writes: ~S" observed-corruptions)
            ;; Final state is one of the published values or the seed.
            (let* ((final (string-right-trim
                           '(#\Newline #\Space)
                           (alfe.protocol.file:read-file-as-string target))))
              (is (or (string= final "seed")
                      (find final allowed-values :test #'string=))
                  "Final content ~S is not one of the published values" final))))
      (delete-workdir workdir)))))))

;;; --- status polling ------------------------------------------------

(test protocol-wait-for-status-matches
  "WAIT-FOR-STATUS returns truthy when status.txt's current line is
exactly the expected string, before the timeout fires."
  (let ((workdir (make-test-workdir "wait-exact")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          ;; INIT-SESSION publishes BOOTING; wait should return T
          ;; immediately.
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status session "BOOTING"
                                                   :timeout 1)
            (declare (ignore elapsed))
            (is (not (null ok)))
            (is (string= "BOOTING" last))))
      (delete-workdir workdir))))

(test protocol-wait-for-status-times-out
  "When the expected status never arrives, WAIT-FOR-STATUS returns
NIL and surfaces the last-seen status for diagnostic purposes —
without throwing a Lisp condition."
  (let ((workdir (make-test-workdir "wait-timeout")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status session "READY 0"
                                                   :timeout 0.3)
            (declare (ignore elapsed))
            (is (null ok))
            (is (string= "BOOTING" last))))
      (delete-workdir workdir))))

(test protocol-status-tolerates-crlf
  "BricsCAD/AutoCAD on Windows write status.txt CRLF-terminated
(`STOPPED\\r\\n`). READ-CURRENT-STATUS must return the bare value and the
EXACT wait-for-status must still match -- otherwise the terminal STOPPED
transition never matches on Windows, the quit action times out, and the
whole run is misreported :ABORTED (then shutdown blocks). Regression for
job 15535444210."
  (let ((workdir (make-test-workdir "status-crlf")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (with-open-file (out (alfe.protocol.file:protocol-session-status-path session)
                               :direction :output :if-exists :supersede
                               :if-does-not-exist :create
                               :external-format :latin-1)
            (write-string (format nil "STOPPED~C~C" #\Return #\Linefeed) out))
          (is (string= "STOPPED"
                       (alfe.protocol.file:read-current-status session)))
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status session "STOPPED" :timeout 1)
            (declare (ignore elapsed))
            (is (not (null ok)))
            (is (string= "STOPPED" last))))
      (delete-workdir workdir))))

(test protocol-wait-for-status-prefix-matches-parameterised
  "WAIT-FOR-STATUS-PREFIX matches `READY 0` / `RUNNING 7` / `DONE 7
OK` etc. by leading prefix, since the counter suffix is set by the
runtime and not known a priori."
  (let ((workdir (make-test-workdir "wait-prefix")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (alfe.protocol.file:write-atomic-file
           (alfe.protocol.file:protocol-session-status-path session)
           "READY 42")
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status-prefix
               session "READY" :timeout 1)
            (declare (ignore elapsed))
            (is (not (null ok)))
            (is (string= "READY 42" last))))
      (delete-workdir workdir))))

;;; --- RUNNING-aware request timeout (alfe-request-timeout-aborts-long-eval) ---
;;;
;;; A request-timeout should measure UNRESPONSIVENESS, not the duration of
;;; a legitimately long (eval ...). These pin the four corners of the
;;; RUNNING-PREFIX / ALIVE-P contract on WAIT-FOR-STATUS-PREFIX without
;;; needing a live CAD: the status file is driven by hand and ALIVE-P is a
;;; plain thunk standing in for UIOP:PROCESS-ALIVE-P.

(defun %publish-status (session text)
  (alfe.protocol.file:write-atomic-file
   (alfe.protocol.file:protocol-session-status-path session)
   text))

(test protocol-wait-prefix-running-aware-outlasts-deadline
  "Once RUNNING N is observed and the process is alive, the wall-clock
deadline is extended: a long eval that publishes DONE well after TIMEOUT
still matches. Proves the deadline no longer kills a live computation."
  (let ((workdir (make-test-workdir "wait-running-extend")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (ticks 0)
               ;; Always "alive"; publishes DONE 1 only after several polls,
               ;; i.e. long after the 0.2 s deadline would otherwise fire.
               (alive-p (lambda ()
                          (incf ticks)
                          (when (= ticks 5)
                            (%publish-status session "DONE 1 OK"))
                          t)))
          (%publish-status session "RUNNING 1")
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status-prefix
               session "DONE 1"
               :timeout 0.2 :running-prefix "RUNNING 1" :alive-p alive-p)
            (is (not (null ok)))
            (is (alfe.protocol.file:starts-with-p last "DONE 1"))
            ;; The match landed AFTER the nominal deadline — it was extended.
            (is (> elapsed 0.2))))
      (delete-workdir workdir))))

(test protocol-wait-prefix-running-aware-aborts-on-dead-process
  "While waiting on a RUNNING eval, a dead process aborts promptly — the
helper returns NIL well before the (long) nominal timeout, rather than
hanging until it elapses."
  (let ((workdir (make-test-workdir "wait-running-dead")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (polls 0)
               ;; Alive for the first few polls, then the engine dies.
               (alive-p (lambda () (incf polls) (<= polls 3))))
          (%publish-status session "RUNNING 1")     ; never advances to DONE
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status-prefix
               session "DONE 1"
               :timeout 30 :running-prefix "RUNNING 1" :alive-p alive-p)
            (is (null ok))
            (is (string= "RUNNING 1" last))
            ;; Aborted on death, not on the 30 s wall-clock.
            (is (< elapsed 5))))
      (delete-workdir workdir))))

(test protocol-wait-prefix-running-aware-still-bounds-handshake
  "The extension only applies AFTER RUNNING N is seen. If the engine
never acknowledges (stuck at READY), the deadline still fires even with a
live process — the handshake window stays bounded."
  (let ((workdir (make-test-workdir "wait-running-handshake")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (alive-p (lambda () t)))          ; alive, but never RUNNING
          (%publish-status session "READY 0")
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status-prefix
               session "DONE 1"
               :timeout 0.3 :running-prefix "RUNNING 1" :alive-p alive-p)
            (is (null ok))
            (is (string= "READY 0" last))
            (is (>= elapsed 0.3))
            (is (< elapsed 3))))              ; timed out, did NOT extend
      (delete-workdir workdir))))

(test protocol-wait-prefix-without-keys-is-a-hard-cap
  "With neither RUNNING-PREFIX nor ALIVE-P (the pre-existing signature, and
the path an explicit --timeout takes), a RUNNING status does NOT extend
anything — the wall-clock cap fires as before."
  (let ((workdir (make-test-workdir "wait-hard-cap")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (%publish-status session "RUNNING 1")   ; running, but no keep-alive
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status-prefix
               session "DONE 1" :timeout 0.3)
            (is (null ok))
            (is (string= "RUNNING 1" last))
            (is (>= elapsed 0.3))
            (is (< elapsed 3))))
      (delete-workdir workdir))))

;;; --- output draining -----------------------------------------------

(test protocol-drain-stdout-incremental
  "DRAIN-STDOUT returns only the *new* text since the previous call,
advancing the session's offset; consecutive drains compose to the
full file contents."
  (let ((workdir (make-test-workdir "drain")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-stdout-path session)))
          ;; First write: 3 lines.
          (with-open-file (out path :direction :output :if-exists :append
                                    :external-format :utf-8)
            (format out "alpha~%beta~%gamma~%"))
          (let ((batch1 (alfe.protocol.file:drain-stdout session)))
            (is (string= (format nil "alpha~%beta~%gamma~%") batch1)))
          ;; Second drain after no writes: empty.
          (is (string= "" (alfe.protocol.file:drain-stdout session)))
          ;; Append a 4th line; drain returns only that one.
          (with-open-file (out path :direction :output :if-exists :append
                                    :external-format :utf-8)
            (format out "delta~%"))
          (let ((batch2 (alfe.protocol.file:drain-stdout session)))
            (is (string= (format nil "delta~%") batch2))))
      (delete-workdir workdir))))

(test protocol-drain-debug-log-incremental
  "DRAIN-DEBUG-LOG behaves like DRAIN-STDOUT but reads from the CAD-
side debug log (workdir/logs/debug.log). Returns \"\" when the file is
absent (the runtime hasn't published anything yet), the new bytes once
the file appears, and \"\" again on a no-change drain. The session's
DEBUG-LOG-PATH is set by INIT-SESSION even though the file isn't
created eagerly."
  (let ((workdir (make-test-workdir "drain-debug")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-debug-log-path session)))
          (is (not (null path)))
          ;; File does not exist yet — drain is a cheap no-op.
          (is (string= "" (alfe.protocol.file:drain-debug-log session)))
          ;; Create the file with two lines.
          (ensure-directories-exist path)
          (with-open-file (out path :direction :output :if-exists :supersede
                                    :if-does-not-exist :create
                                    :external-format :utf-8)
            (format out "[CAD] hello~%[CAD] entering loop~%"))
          (let ((batch (alfe.protocol.file:drain-debug-log session)))
            (is (search "[CAD] hello" batch))
            (is (search "[CAD] entering loop" batch)))
          ;; No new bytes: empty drain.
          (is (string= "" (alfe.protocol.file:drain-debug-log session)))
          ;; Append a third line; drain returns only that.
          (with-open-file (out path :direction :output :if-exists :append
                                    :external-format :utf-8)
            (format out "[CAD] crash~%"))
          (let ((batch (alfe.protocol.file:drain-debug-log session)))
            (is (search "[CAD] crash" batch))
            (is (not (search "[CAD] hello" batch)))))
      (delete-workdir workdir))))

(test protocol-stream-debug-log-to-logger-counts-lines
  "STREAM-DEBUG-LOG-TO-LOGGER drains and returns the number of non-
empty lines surfaced through the alfe logger. The actual log emission
is exercised in practice by the polling helpers."
  (let ((workdir (make-test-workdir "stream-debug")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-debug-log-path session)))
          ;; Nothing on disk: 0 lines streamed.
          (is (zerop (alfe.protocol.file:stream-debug-log-to-logger session)))
          ;; Write three CAD lines.
          (ensure-directories-exist path)
          (with-open-file (out path :direction :output :if-exists :supersede
                                    :if-does-not-exist :create
                                    :external-format :utf-8)
            (format out "[CAD] one~%[CAD] two~%[CAD] three~%"))
          (is (= 3 (alfe.protocol.file:stream-debug-log-to-logger session)))
          ;; Second call streams 0 (offset advanced past the previous tail).
          (is (zerop (alfe.protocol.file:stream-debug-log-to-logger session))))
      (delete-workdir workdir))))

(test protocol-drain-stdout-survives-utf8
  "A drain that lands across multi-byte boundaries does not split a
character (the runtime appends line-at-a-time, so this is structurally
safe; we still test the path explicitly)."
  (let ((workdir (make-test-workdir "drain-utf8")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-stdout-path session)))
          (with-open-file (out path :direction :output :if-exists :append
                                    :external-format :utf-8)
            (format out "caf~A~%" (code-char 233))) ; "café"
          (let ((batch (alfe.protocol.file:drain-stdout session)))
            (is (search (string (code-char 233)) batch))))
      (delete-workdir workdir))))

;;; --- robust console decoding (alfe-accoreconsole-encoding.issue) ---------

(defun %ascii-as-utf16le (string &key bom)
  "STRING as a UTF-16LE octet vector (each ASCII char -> lo byte, 0)."
  (let ((bytes (if bom (list #xFF #xFE) '())))
    (loop for ch across string
          do (setf bytes (append bytes (list (char-code ch) 0))))
    (make-array (length bytes) :element-type '(unsigned-byte 8)
                               :initial-contents bytes)))

(test decode-console-octets-utf16le
  "accoreconsole on a non-UTF-8 Windows writes UTF-16LE; the decoder must
recover the ASCII (with or without a BOM), not signal."
  (is (string= "ALL ENTITY PROBES PASSED"
               (alfe.protocol.file::decode-console-octets
                (%ascii-as-utf16le "ALL ENTITY PROBES PASSED"))))
  (is (string= "ok"
               (alfe.protocol.file::decode-console-octets
                (%ascii-as-utf16le "ok" :bom t)))))

(test decode-console-octets-utf8-and-latin1
  "UTF-8 (incl. a BOM) decodes correctly; an invalid byte degrades to its
Latin-1 character instead of signalling."
  ;; UTF-8 "café"
  (is (string= (format nil "caf~A" (code-char 233))
               (alfe.protocol.file::decode-console-octets
                (make-array 5 :element-type '(unsigned-byte 8)
                              :initial-contents '(#x63 #x61 #x66 #xC3 #xA9)))))
  ;; UTF-8 BOM + "hi"
  (is (string= "hi"
               (alfe.protocol.file::decode-console-octets
                (make-array 5 :element-type '(unsigned-byte 8)
                              :initial-contents '(#xEF #xBB #xBF #x68 #x69)))))
  ;; a lone 0xEA (invalid UTF-8 lead) -> Latin-1 ê, no error
  (is (string= (format nil "~A" (code-char #xEA))
               (alfe.protocol.file::decode-console-octets
                (make-array 1 :element-type '(unsigned-byte 8)
                              :initial-contents '(#xEA))))))

(test drain-channel-reads-utf16le-verdict
  "The CI regression: a channel file written as UTF-16LE (accoreconsole)
drains to readable text, so the probe verdict line survives."
  (let ((workdir (make-test-workdir "drain-utf16")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-stdout-path session)))
          (with-open-file (out path :direction :output :if-exists :append
                                    :element-type '(unsigned-byte 8))
            (loop for b across (%ascii-as-utf16le
                                (format nil "ALL SELECTION PROBES PASSED~%"))
                  do (write-byte b out)))
          (let ((batch (alfe.protocol.file:drain-stdout session)))
            (is (search "ALL SELECTION PROBES PASSED" batch))))
      (delete-workdir workdir))))

;;; --- line-to-form reader -------------------------------------------

(test protocol-read-balanced-form-single-atom
  "A single atom (the spec's `42` example) returns balanced on the
first line."
  (let* ((source-lines '("42"))
         (idx 0))
    (multiple-value-bind (text eof)
        (alfe.protocol.file:read-balanced-form-from-lines
         (lambda ()
           (and (< idx (length source-lines))
                (prog1 (nth idx source-lines) (incf idx)))))
      (is (null eof))
      (is (string= "42" text)))))

(test protocol-read-balanced-form-multi-line
  "A multi-line list — open paren on line 1, close paren on line 3 —
accumulates until balanced. Mirrors the spec's `Cas d'usage:
interactive read` example."
  (let* ((source-lines (list "(+" "  1" "  2)"))
         (idx 0))
    (multiple-value-bind (text eof)
        (alfe.protocol.file:read-balanced-form-from-lines
         (lambda ()
           (and (< idx (length source-lines))
                (prog1 (nth idx source-lines) (incf idx)))))
      (is (null eof))
      (is (search "(+" text))
      (is (search "2)" text)))))

(test protocol-read-balanced-form-on-eof
  "An empty line-source returns (values nil t) — the EOF marker the
caller uses to break its outer loop."
  (multiple-value-bind (text eof)
      (alfe.protocol.file:read-balanced-form-from-lines
       (lambda () nil))
    (is (null text))
    (is (not (null eof)))))

(test protocol-incomplete-cad-expression-is-refused
  "CHECK-EXPRESSION-COMPLETE refuses a request text left open -- a string
(what PowerShell 5.1 makes of -x '(= \"\" x)'), a list -- with the reader's
error, which ends the run with EX_DATAERR (65) as the clautolisp engine does;
a complete text, and one the CAD's reader alone may judge, pass
(verify-epure-api-rows-test-unloaded-functions)."
  (dolist (text '("(print (= \" (toutes_options nil)))" "(print (+ 1 2)"))
    (let ((condition (handler-case
                         (progn (alfe.cli::check-expression-complete text) nil)
                       (error (c) c))))
      (is (not (null condition)) "~S was not refused" text)
      (when condition
        (is (= clautolisp.sysexits:+ex-dataerr+
               (alfe.error:exit-code-for-condition condition))
            "~S: exit ~A" text (alfe.error:exit-code-for-condition condition)))))
  (is (eq t (alfe.cli::check-expression-complete
             "(print (= \"\" (toutes_options nil)))")))
  (is (eq t (alfe.cli::check-expression-complete
             "(print (and com_way com_tl_continu T))"))))

;;; --- control commands ----------------------------------------------

(test protocol-send-control-validates-command
  "SEND-CONTROL refuses anything outside :ping / :shutdown /
:interrupt with a structured BACKEND-PROTOCOL-ERROR."
  (let ((workdir (make-test-workdir "control-validate")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (signals alfe.error:backend-protocol-error
            (alfe.protocol.file:send-control session :no-such-command)))
      (delete-workdir workdir))))

(test protocol-send-control-publishes
  "SEND-CONTROL atomically publishes the documented uppercase text
for the recognised keywords."
  (let ((workdir (make-test-workdir "control-publish")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-control-path session)))
          (alfe.protocol.file:send-control session :ping)
          (is (string= (format nil "PING~%")
                       (alfe.protocol.file:read-file-as-string path)))
          ;; Simulate the runtime consuming the file before the next send.
          (delete-file path)
          (alfe.protocol.file:send-control session :shutdown)
          (is (string= (format nil "SHUTDOWN~%")
                       (alfe.protocol.file:read-file-as-string path))))
      (delete-workdir workdir))))

(test protocol-send-stdin-waits-for-prior-consumption
  "When stdin.txt is still occupied by an earlier publication, the
sender blocks until it's freed (the runtime consumed it). We
simulate the runtime by deleting the file from a background thread
after a short delay; SEND-STDIN should succeed within the timeout."
  (let ((workdir (make-test-workdir "stdin-wait")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-stdin-path session)))
          (alfe.protocol.file:write-atomic-file path "(first)")
          ;; Background "runtime" consumes after a short delay.
          (let ((consumer
                  (bordeaux-threads:make-thread
                   (lambda ()
                     (sleep 0.1)
                     (when (probe-file path) (delete-file path))))))
            (alfe.protocol.file:send-stdin session "(second)" :wait-timeout 2)
            (bordeaux-threads:join-thread consumer))
          (is (string= (format nil "(second)~%")
                       (alfe.protocol.file:read-file-as-string path))))
      (delete-workdir workdir))))

;;; --- run-common.lsp emitter ----------------------------------------

(test protocol-emit-run-common-lsp-contains-globals
  "The emitter writes a syntactically-acceptable AutoLISP file that
sets every documented *AUTOLISP-* and *AUTOLISP_* global, in both
hyphen and underscore spellings, so the upstream runtime (which
expects underscore) and the spec (which documents hyphen) both
work without us forking the runtime."
  (let ((workdir (make-test-workdir "emit-lsp")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:emit-run-common-lsp session)))
          (is (probe-file path))
          (let ((content (alfe.protocol.file:read-file-as-string path)))
            ;; Hyphen variants
            (is (search "*AUTOLISP-PROTOCOL-STATUSFILE*" content))
            (is (search "*AUTOLISP-PROTOCOL-STDINFILE*" content))
            (is (search "*AUTOLISP-PROTOCOL-DIR*" content))
            (is (search "*AUTOLISP-DEBUG*" content))
            ;; The run-common.lsp protocol generation moved from
            ;; *AUTOLISP-VERSION* to *AUTOLISP-RUNCOMMON-VERSION*
            ;; so the CLI-derived *AUTOLISP-VERSION* (alfe build
            ;; version string from transmit-options.issue) can
            ;; occupy its canonical name without colliding.
            (is (search "*AUTOLISP-RUNCOMMON-VERSION*" content))
            ;; Underscore variants (what the actual runtime reads)
            (is (search "*AUTOLISP_PROTOCOL_STATUSFILE*" content))
            (is (search "*AUTOLISP_PROTOCOL_STDINFILE*" content))
            (is (search "*AUTOLISP_PROTOCOL_DIR*" content))
            (is (search "*AUTOLISP_DEBUG*" content))
            (is (search "*AUTOLISP_RUNCOMMON_VERSION*" content))))
      (delete-workdir workdir))))

(test protocol-emit-run-common-lsp-installs-variadic-shadows
  "The emitted run-common.lsp contains the alfe-host-supports-rest-p
probe and the variadic shadow definitions for princ/print/prin1/
prompt that fire when the probe succeeds. This replaces the
walk-rewriting normalize approach with a native-arity shadow that
preserves the user's reader-built cons cells — same fix scope as
1.1.10, but at the source rather than papering over normalize.

The shadows use `(&rest args)' — BricsCAD V26's native spelling
(confirmed by Bricsys support). The emitted run-common.lsp runs
inside the CAD's own runtime, so the BricsCAD spelling is what
reaches its defun parser; clautolisp's parser accepts `&REST' too,
so the emitted file also loads correctly under the cador used by
the test suite. (A bare `&' is no separator anywhere: an ordinary
symbol since pjb's 2026-10-23 ruling.)"
  ;; The bridge block (which carries the variadic shadows) is
  ;; emitted only when BOTH the bootstrap and the runtime LSP are
  ;; staged — emit-run-common-lsp gates the bridge inside the
  ;; runtime-staged branch (so a session that intentionally
  ;; doesn't load the protocol runtime, e.g. an ad-hoc script run,
  ;; doesn't get the bridge either). Stage both before checking.
  (let* ((workdir (make-test-workdir "emit-variadic"))
         (fake-boot (merge-pathnames "fake-bootstrap.lsp" workdir))
         (fake-rt   (merge-pathnames "fake-runtime.lsp" workdir)))
    (unwind-protect
        (progn
          (with-open-file (out fake-boot :direction :output
                                         :if-exists :supersede
                                         :if-does-not-exist :create
                                         :external-format :utf-8)
            (format out ";; fake bootstrap~%(setq fake-boot t)~%"))
          (with-open-file (out fake-rt :direction :output
                                       :if-exists :supersede
                                       :if-does-not-exist :create
                                       :external-format :utf-8)
            (format out ";; fake runtime~%(setq fake-rt t)~%"))
          (let* ((session (alfe.protocol.file:init-session
                           workdir
                           :bootstrap-lsp-source fake-boot
                           :runtime-lsp-source fake-rt))
                 (_ (alfe.protocol.file:stage-bootstrap-lsp session))
                 (__ (alfe.protocol.file:stage-runtime-lsp session))
                 (path (alfe.protocol.file:emit-run-common-lsp session)))
            (declare (ignore _ __))
            (is (probe-file path))
            (let ((content (alfe.protocol.file:read-file-as-string path)))
              ;; The host-capability probe.
              (is (search "(defun alfe-host-supports-rest-p" content))
              (is (search "__alfe-amp-rest-probe" content))
              ;; The variadic shadows installed under the YES branch.
              (is (search "(defun princ (&rest alfe--args)" content))
              (is (search "(defun print (&rest alfe--args)" content))
              (is (search "(defun prin1 (&rest alfe--args)" content))
              (is (search "(defun prompt (&rest alfe--args)" content))
              ;; The no-op normalize override that's the whole
              ;; point — with variadic shadows in place, walking
              ;; the form is unnecessary. Identity-fn preserves
              ;; cons-cell identity.
              (is (search "(defun autolisp-normalize-princ-call (alfe--form) alfe--form)"
                          content))
              ;; The fallback debug log for hosts that lack &rest.
              (is (search "host lacks &rest" content))
              ;; Regression (issues/closed/alfe-bricscad-open.issue):
              ;; (princ obj filedes) / (print …) / (prin1 …) must route
              ;; to the open file descriptor, NOT leak onto
              ;; protocol/stdout.txt. The variadic shadows test (cadr
              ;; args) and write through autolisp-write-string-to-file.
              (is (search "((cadr alfe--args)" content))
              (is (search "autolisp-write-string-to-file" content))
              ;; The old comment that documented the drop as intended
              ;; must be gone, so a future reader can't reinstate it.
              (is (not (search "filedes silently dropped" content))))))
      (delete-workdir workdir))))

(test protocol-stage-bootstrap-lsp-copies-into-runtime-subdir
  "STAGE-BOOTSTRAP-LSP copies the BOOTSTRAP-LSP-SOURCE file to
workdir/runtime/autolisp-bootstrap.lsp and records the staged path
on the session, mirroring STAGE-RUNTIME-LSP. With no source set the
function is a no-op."
  (let ((workdir (make-test-workdir "stage-bootstrap")))
    (unwind-protect
        (let ((src (merge-pathnames "fake-bootstrap.lsp" workdir)))
          ;; Create a fake source file we can stage.
          (with-open-file (out src :direction :output :if-exists :supersede
                                   :if-does-not-exist :create
                                   :external-format :utf-8)
            (format out ";; fake bootstrap~%(setq fake-bootstrap-loaded t)~%"))
          ;; Without :bootstrap-lsp-source the stage is a no-op.
          (let ((session (alfe.protocol.file:init-session workdir)))
            (is (null (alfe.protocol.file:stage-bootstrap-lsp session)))
            (is (null (alfe.protocol.file:protocol-session-bootstrap-lsp-staged
                       session))))
          ;; With the source set it copies + records.
          (let* ((session (alfe.protocol.file:init-session
                          workdir :bootstrap-lsp-source src))
                 (staged (alfe.protocol.file:stage-bootstrap-lsp session)))
            (is (not (null staged)))
            (is (probe-file staged))
            (is (search "autolisp-bootstrap.lsp" (namestring staged)))
            (is (eq staged
                    (alfe.protocol.file:protocol-session-bootstrap-lsp-staged
                     session)))
            ;; Content should round-trip verbatim.
            (let ((content (alfe.protocol.file:read-file-as-string staged)))
              (is (search "fake-bootstrap-loaded" content)))))
      (delete-workdir workdir))))

(test protocol-emit-run-common-lsp-loads-bootstrap-before-runtime
  "When both autolisp-bootstrap.lsp and autolisp-remote-io.lsp are
staged, the emitted run-common.lsp issues a (load ...) for the
bootstrap *before* the runtime — order matters because the runtime's
server loop calls into helpers defined in the bootstrap."
  (let ((workdir (make-test-workdir "emit-load-order")))
    (unwind-protect
        (let* ((bootstrap-src (merge-pathnames "fake-bootstrap.lsp" workdir))
               (runtime-src   (merge-pathnames "fake-runtime.lsp" workdir)))
          (with-open-file (out bootstrap-src :direction :output
                                             :if-exists :supersede
                                             :if-does-not-exist :create
                                             :external-format :utf-8)
            (write-string ";; fake bootstrap" out))
          (with-open-file (out runtime-src :direction :output
                                           :if-exists :supersede
                                           :if-does-not-exist :create
                                           :external-format :utf-8)
            (write-string ";; fake runtime" out))
          (let* ((session (alfe.protocol.file:init-session
                          workdir
                          :bootstrap-lsp-source bootstrap-src
                          :runtime-lsp-source runtime-src)))
            (alfe.protocol.file:stage-bootstrap-lsp session)
            (alfe.protocol.file:stage-runtime-lsp session)
            (let* ((path (alfe.protocol.file:emit-run-common-lsp session))
                   (content (alfe.protocol.file:read-file-as-string path))
                   ;; Search for the LOAD invocations specifically — the
                   ;; runtime path also appears earlier in the file as
                   ;; the value of the *AUTOLISP-PROTOCOL-RUNTIMEFILE*
                   ;; setq, so a plain filename search would find that
                   ;; first.
                   (bootstrap-load-pos
                    (search "loading bootstrap:" content))
                   (runtime-load-pos
                    (search "loading runtime:" content)))
              (is (integerp bootstrap-load-pos))
              (is (integerp runtime-load-pos))
              ;; Bootstrap must load BEFORE the runtime.
              (is (< bootstrap-load-pos runtime-load-pos))
              ;; And the server-loop call follows both.
              (let ((loop-pos (search "(vl-catch-all-apply 'autolisp-protocol-server-loop"
                                      content)))
                (is (integerp loop-pos))
                (is (< runtime-load-pos loop-pos))))))
      (delete-workdir workdir))))

(test cad-common-discover-bootstrap-lsp-finds-vendored
  "DISCOVER-BOOTSTRAP-LSP resolves the in-tree autolisp-bootstrap.lsp
via ASDF's system registry. When the vendored copy isn't on disk (a
stripped install) the test exits cleanly without an assertion — FiveAM
counts that as a pass."
  (let ((path (alfe.backend.cad-common:discover-bootstrap-lsp)))
    (when path
      (is (not (null (probe-file path))))
      (is (integerp (search "autolisp-bootstrap.lsp" path))))))

;;; --- heartbeat -----------------------------------------------------

(test protocol-read-heartbeat-empty-returns-nil
  "When the runtime has not yet published a heartbeat, READ-HEARTBEAT
returns NIL — *not* an error. The spec calls heartbeat publication
optional."
  (let ((workdir (make-test-workdir "heartbeat-empty")))
    (unwind-protect
        (let ((session (alfe.protocol.file:init-session workdir)))
          (is (null (alfe.protocol.file:read-heartbeat session))))
      (delete-workdir workdir))))

(test protocol-read-heartbeat-last-line
  "READ-HEARTBEAT returns the last non-empty line of heartbeat.txt
when the runtime has published one or more timestamps."
  (let ((workdir (make-test-workdir "heartbeat-line")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (path (alfe.protocol.file:protocol-session-heartbeat-path session)))
          (with-open-file (out path :direction :output :if-exists :supersede
                                    :if-does-not-exist :create
                                    :external-format :utf-8)
            (format out "2026-01-01T00:00:00~%2026-05-23T12:34:56~%"))
          (is (string= "2026-05-23T12:34:56"
                       (alfe.protocol.file:read-heartbeat session))))
      (delete-workdir workdir))))

;;; --- end-to-end mock CAD -------------------------------------------

(defun mock-cad-runtime (session seen-p)
  "A tiny CAD-side runtime emulator. Runs the documented state
machine — BOOTING (already published by INIT-SESSION) → READY 0 →
RUNNING 1 → DONE 1 OK → READY 1 → STOPPING → STOPPED.

RUNNING, DONE and STOPPING are transient: each is held until SEEN-P, a
function of its name, says that the alfe side has seen it (10 s at most).
A fixed pause is no guarantee under a full-suite load: the poll that comes
after it waits out its timeout for a state that never returns
(timing-flakes-in-process-and-socket-tests, and again on 2026-12-24).

When stdin.txt arrives between READY 0 and RUNNING 1, the runtime
treats its content as the request body, writes the body verbatim
to stdout.txt (so the test can verify the round-trip), and deletes
stdin.txt (destructive consumption per the spec)."
  (flet ((hold (state)
           (loop repeat 1000 until (funcall seen-p state) do (sleep 0.01))))
    (alfe.protocol.file:write-atomic-file
     (alfe.protocol.file:protocol-session-status-path session)
     "READY 0")
    ;; Wait briefly for a request on stdin.txt
    (let ((stdin-path (alfe.protocol.file:protocol-session-stdin-path session))
          (request nil)
          (deadline (+ (get-internal-real-time)
                       (* 20 internal-time-units-per-second))))
      (loop until (probe-file stdin-path)
            when (> (get-internal-real-time) deadline)
              do (return)
            do (sleep 0.02))
      (when (probe-file stdin-path)
        (setf request (alfe.protocol.file:read-file-as-string stdin-path))
        (delete-file stdin-path))
      (alfe.protocol.file:write-atomic-file
       (alfe.protocol.file:protocol-session-status-path session)
       "RUNNING 1")
      (hold "RUNNING")
      ;; Echo the request to stdout.
      (when request
        (with-open-file (out (alfe.protocol.file:protocol-session-stdout-path session)
                             :direction :output :if-exists :append
                             :external-format :utf-8)
          (write-string request out)))
      (alfe.protocol.file:write-atomic-file
       (alfe.protocol.file:protocol-session-status-path session)
       "DONE 1 OK")
      (hold "DONE")
      (alfe.protocol.file:write-atomic-file
       (alfe.protocol.file:protocol-session-status-path session)
       "READY 1")
      ;; Wait for SHUTDOWN.
      (let ((control-path (alfe.protocol.file:protocol-session-control-path session))
            (deadline (+ (get-internal-real-time)
                         (* 20 internal-time-units-per-second))))
        (loop until (let ((text (alfe.protocol.file:read-file-as-string control-path)))
                      (search "SHUTDOWN" text))
              when (> (get-internal-real-time) deadline)
                do (return)
              do (sleep 0.02))
        (when (probe-file control-path) (delete-file control-path)))
      (alfe.protocol.file:write-atomic-file
       (alfe.protocol.file:protocol-session-status-path session)
       "STOPPING")
      (hold "STOPPING")
      (alfe.protocol.file:write-atomic-file
       (alfe.protocol.file:protocol-session-status-path session)
       "STOPPED"))))

(test protocol-mock-cad-full-lifecycle
  "End-to-end: the mock CAD runs the documented state machine in a
background thread; alfe waits for each transition with the
documented poll primitives and sends a request + shutdown. Every
transition must be observed within the timeout."
  (let ((workdir (make-test-workdir "mock-cad")))
    (unwind-protect
        (let* ((session (alfe.protocol.file:init-session workdir))
               (seen '())
               (cad-thread
                 (bordeaux-threads:make-thread
                  (lambda ()
                    (mock-cad-runtime session
                                      (lambda (state)
                                        (member state seen :test #'string=))))
                  :name "mock-cad-runtime")))
          ;; BOOTING is already published; first observable transition
          ;; is READY 0.
          (is (alfe.protocol.file:wait-for-status-prefix
               session "READY" :timeout 10))
          ;; Issue a request.
          (alfe.protocol.file:send-stdin session "(+ 1 2)")
          ;; Wait for the runtime to start, finish, and re-publish READY.
          (is (alfe.protocol.file:wait-for-status-prefix
               session "RUNNING" :timeout 10))
          (push "RUNNING" seen)
          (is (alfe.protocol.file:wait-for-status-prefix
               session "DONE" :timeout 10))
          (push "DONE" seen)
          (multiple-value-bind (ok elapsed last)
              (alfe.protocol.file:wait-for-status session "READY 1"
                                                   :timeout 10)
            (declare (ignore elapsed))
            (is (not (null ok)))
            (is (string= "READY 1" last)))
          ;; Now we can drain stdout and find the echoed request.
          (let ((stdout (alfe.protocol.file:drain-stdout session)))
            (is (search "(+ 1 2)" stdout)))
          ;; Request shutdown and assert the runtime walks the rest of
          ;; the state machine.
          (alfe.protocol.file:send-control session :shutdown)
          (is (alfe.protocol.file:wait-for-status
               session "STOPPING" :timeout 10))
          (push "STOPPING" seen)
          (is (alfe.protocol.file:wait-for-status
               session "STOPPED" :timeout 10))
          (bordeaux-threads:join-thread cad-thread))
      (delete-workdir workdir))))

;;; --- G2: console-encoding decode ------------------------------------

(defun %octets (&rest bs)
  (make-array (length bs) :element-type '(unsigned-byte 8) :initial-contents bs))

(test decode-console-octets-honours-explicit-encoding
  "G2: DECODE-CONSOLE-OCTETS honours an explicit ENCODING; the default
:AUTO keeps the robust auto-detect cascade (behaviour-preserving), while an
explicit codec forces that interpretation of the SAME octets. Aliases and
string designators resolve alike; unknown codecs fall back to :AUTO and it
never signals."
  (flet ((dec (bs enc) (alfe.protocol.file:decode-console-octets bs enc)))
    ;; byte 0x80: cp1252 -> euro U+20AC; iso-8859-1 -> the C1 control U+0080
    (let ((b (%octets #x41 #x80 #x42)))                       ; "A" <0x80> "B"
      (is (string= (format nil "A~cB" (code-char #x20AC)) (dec b :cp1252)))
      (is (string= (format nil "A~cB" (code-char #x80))   (dec b :iso-8859-1)))
      (is (string= (dec b :cp1252)     (dec b "windows-1252")))  ; alias + string
      (is (string= (dec b :iso-8859-1) (dec b "latin1"))))
    ;; UTF-8 bytes of é: :utf-8 -> one char U+00E9; :iso-8859-1 -> two bytes
    (let ((b (%octets #x41 #xC3 #xA9 #x42)))
      (is (string= (format nil "A~cB" (code-char #xE9)) (dec b :utf-8)))
      (is (= 4 (length (dec b :iso-8859-1)))))
    ;; UTF-16LE "Aé"
    (is (string= (format nil "A~c" (code-char #xE9))
                 (dec (%octets #x41 #x00 #xE9 #x00) :utf-16le)))
    ;; :AUTO (the default arg) reproduces the cascade: a UTF-8 BOM decodes UTF-8
    (is (string= (format nil "A~c" (code-char #xE9))
                 (alfe.protocol.file:decode-console-octets
                  (%octets #xEF #xBB #xBF #x41 #xC3 #xA9))))
    ;; unrecognised codec -> :AUTO fallback, never signals
    (is (string= "AB" (dec (%octets #x41 #x42) :ebcdic-us)))
    ;; empty stays empty
    (is (string= "" (dec (%octets) :cp1252)))))

;;; --- a signalling -x form must be reported as a FAILURE --------------
;;;
;;; alfe-eval-x-output-lost-on-cad. alfe overrides the runtime's
;;; AUTOLISP-EVAL-REQUEST-FORM (the override is emitted into
;;; run-common.lsp) so a non-LOAD form is written to alfe-eval.lsp and
;;; run through the host's native LOAD. That override used to call
;;;
;;;   (vl-catch-all-apply 'load (list path))
;;;
;;; and DISCARD the result. It runs INSIDE the protocol server loop's
;;; own guard, so swallowing the error there left the loop with a clean
;;; return: every -x form that signalled was published as `DONE N OK',
;;; alfe exited 0, protocol/stderr.txt stayed empty and the form's
;;; output was simply missing. pjb hit it against BricsCAD V25 under
;;; EPURE -- two -x expressions, both wrong, reported as two successes
;;; with a blank line for output.
;;;
;;; The first test pins the emitted text; the second actually RUNS the
;;; emitted runtime. Nothing in this suite had ever executed
;;; run-common.lsp in an AutoLISP engine before -- the mock CADs are
;;; Lisp threads that publish status strings by hand, and none of them
;;; has a FAIL branch, which is exactly why a runtime that never
;;; reported a failure looked healthy. clautolisp IS an AutoLISP engine,
;;; so it can host the emitted file and answer the question for real.

(defun %vendored-runtime-source (basename)
  (asdf:system-relative-pathname
   "autolisp-front-end/backend-cad-common"
   (concatenate 'string "source/runtime/" basename)))

(defun emit-run-common-with-real-runtime (workdir &key assume-no-rest-p
                                                       dialect
                                                       open-write-ccs
                                                       open-write-arg
                                                       (explicit-no-rest-p t))
  "Emit run-common.lsp into WORKDIR with the REAL vendored bootstrap
and runtime staged (the emit tests above use fakes). Returns the
session and the emitted path. ASSUME-NO-REST-P selects the shadow path
AutoCAD takes instead of the one BricsCAD takes; with
EXPLICIT-NO-REST-P NIL the keyword is not passed at all, so the
emitter's target-derived default decides. DIALECT, a --dialect name,
is stamped into the emitted file and is what the engine's
portability warnings are judged against. OPEN-WRITE-CCS / OPEN-WRITE-ARG
are passed to the emitter (*ALFE-OPEN-WRITE-CCS* / *ALFE-OPEN-WRITE-ARG*)."
  (let ((session (alfe.protocol.file:init-session
                  workdir
                  :bootstrap-lsp-source (%vendored-runtime-source
                                         "autolisp-bootstrap.lsp")
                  :runtime-lsp-source (%vendored-runtime-source
                                       "autolisp-remote-io.lsp")))
        (options (when dialect
                   (alfe.cli:parse-arguments (list "--dialect" dialect)))))
    (alfe.protocol.file:stage-bootstrap-lsp session)
    (alfe.protocol.file:stage-runtime-lsp session)
    (values session
            (if explicit-no-rest-p
                (alfe.protocol.file:emit-run-common-lsp
                 session :cli-options options
                         :open-write-ccs open-write-ccs
                         :open-write-arg open-write-arg
                         :assume-no-rest-p assume-no-rest-p)
                (alfe.protocol.file:emit-run-common-lsp
                 session :cli-options options
                         :open-write-ccs open-write-ccs
                         :open-write-arg open-write-arg)))))

(defun clautolisp-engine-binary ()
  "First existing clautolisp-sbcl among the documented search paths,
or NIL. Same discovery the :subprocess backend variant uses."
  (dolist (candidate (alfe.backend.clautolisp::candidate-clautolisp-binaries))
    (when (and candidate (probe-file candidate))
      (return (namestring (truename candidate))))))

(defun hosted-engine-command (binary &rest arguments)
  "The command line of an engine a test hosts: BINARY with ARGUMENTS, told to
end with this process. The clean-up forms of the tests end their engines, but
they do not run when the test process is killed, as it is when its CI job is
cancelled; the engine then polled for days
(hosted-engine-orphans-after-killed-parent)."
  (list* binary "--exit-with-parent"
         (princ-to-string (alfe.workdir::current-pid))
         arguments))

(defun set-environment-variable (name value)
  "Set NAME to VALUE in THIS process's environment, so a process
launched afterwards inherits it. UIOP exposes no portable setter and
this UIOP's LAUNCH-PROGRAM takes no :ENVIRONMENT, so this is the one
place with implementation-specific code; an `env NAME=V cmd' prefix
would not work on the native MS-Windows lane. Returns the previous
value, or NIL."
  (let ((previous (uiop:getenv name)))
    #+sbcl (progn (require :sb-posix)
                  (funcall (find-symbol "SETENV" "SB-POSIX") name value 1))
    #+ccl (ccl:setenv name value t)
    #-(or sbcl ccl) (declare (ignore value))
    previous))

(defun trustedpaths-spec (workdir)
  "A TRUSTEDPATHS value (semicolon-separated, AutoCAD syntax) naming
WORKDIR and the two subdirectories alfe loads from. clautolisp seeds
the TRUSTEDPATHS sysvar from the environment variable of the same name
in every dialect, so exporting this before the engine starts is how an
INVOCATION declares alfe's own staged runtime trusted -- SECURELOAD
otherwise reports every one of those loads, and a host set to
SECURELOAD=2 would refuse them outright
\(alfe-cad-workdir-not-in-trustedpaths)."
  (format nil "~A;~A;~A"
          (namestring workdir)
          (namestring (merge-pathnames "runtime/" workdir))
          (namestring (merge-pathnames "protocol/" workdir))))

(test protocol-emitted-eval-override-resignals-the-load-error
  "The emitted AUTOLISP-EVAL-REQUEST-FORM must not swallow the error
LOAD raises for the user's form. It keeps the guard (the runtime flags
are published even for a failing turn) and re-signals afterwards, by
MESSAGE so the server loop's AUTOLISP-QUIT-SIGNAL-P test still
recognises a quit."
  (let ((workdir (make-test-workdir "emit-resignal")))
    (unwind-protect
        (multiple-value-bind (session path)
            (emit-run-common-with-real-runtime workdir)
          (declare (ignore session))
          (let ((content (alfe.protocol.file:read-file-as-string path)))
            ;; The outcome is bound, tested, and re-signalled.
            (is (search "(setq alfe--err (vl-catch-all-apply 'load (list alfe--path)))"
                        content))
            (is (search "(vl-catch-all-error-p alfe--err)" content))
            ;; Re-signalled through autolisp-raise, never `error': that
            ;; function does not exist on AutoCAD
            ;; (alfe-autocad-error-primitive-masks-load-failure).
            (is (search "(if alfe--err (autolisp-raise alfe--err) alfe--r)" content))
            (is (not (search "(error alfe--err)" content)))
            ;; ERR must be a local of the override, not a global left
            ;; behind in the CAD's symbol table.
            (is (search "(defun autolisp-eval-request-source (alfe--form alfe--source / alfe--r alfe--err"
                        content))
            ;; The discarding shape must not come back: the ONLY
            ;; occurrence of the load call is the one bound to ERR.
            (let ((pos (search "(vl-catch-all-apply 'load (list alfe--path))"
                               content)))
              (is (not (null pos)))
              (when pos
                (is (string= "(setq alfe--err "
                             (subseq content (- pos 16) pos))
                    "the load call's value is dropped again")))))
      (delete-workdir workdir))))

(test protocol-waiting-engine-sleeps-instead-of-spinning
  "An engine that waits for a request sleeps: the loop that spins on the clock
is not run (it took a whole core, deferred-idle-hosted-engine-cpu)."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; hosted-runtime test skipped.")
        (dolist (dialect '("strict" "autocad-2022" "bricscad-v26"))
          (let ((workdir (make-test-workdir "hosted-idle"))
                (engine nil))
            (unwind-protect
                 (multiple-value-bind (session path)
                     (emit-run-common-with-real-runtime workdir :dialect dialect)
                   (set-environment-variable "TRUSTEDPATHS"
                                             (trustedpaths-spec workdir))
                   (setf engine (uiop:launch-program
                                 (hosted-engine-command binary "-norc" "-q"
                                       "--dialect" dialect
                                       "-l" (namestring path))
                                 :output nil :error-output nil))
                   (is (alfe.protocol.file:wait-for-status-prefix
                        session "READY" :timeout 60))
                   (alfe.protocol.file:send-stdin
                    session
                    "(defun autolisp-busy-wait-ms (ms) (setq *idle-spun* T))")
                   (is (alfe.protocol.file:wait-for-status-prefix
                        session "DONE 1 OK" :timeout 30))
                   ;; The engine waits for the next request meanwhile.
                   (sleep 0.5)
                   (alfe.protocol.file:send-stdin
                    session "(print (if *idle-spun* \"SPUN\" \"SLEPT\"))")
                   (is (alfe.protocol.file:wait-for-status-prefix
                        session "DONE 2 OK" :timeout 30))
                   (is (search "SLEPT"
                               (alfe.protocol.file:read-file-as-string
                                (alfe.protocol.file:protocol-session-stdout-path
                                 session)))
                       "~A spins on the clock" dialect))
              (when engine
                (ignore-errors (uiop:terminate-process engine :urgent t))
                (ignore-errors (uiop:wait-process engine)))
              (delete-workdir workdir)))))))

(test protocol-signalling-form-is-reported-fail-not-ok
  "Acceptance, with a real AutoLISP engine and no CAD: clautolisp
hosts the emitted run-common.lsp, and a form that signals is published
as `DONE 1 FAIL' with the diagnostic on protocol/stderr.txt -- not as
`DONE 1 OK' with silence. A well-formed form still lands on OK and its
printed value still reaches protocol/stdout.txt. Skipped when
clautolisp-sbcl is not on disk (a fresh checkout runs `make test`
before `make build-clautolisp-sbcl`)."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; hosted-runtime test skipped.")
        (let ((workdir (make-test-workdir "hosted-fail"))
              (engine nil))
          (unwind-protect
               (multiple-value-bind (session path)
                   (emit-run-common-with-real-runtime workdir)
                 (set-environment-variable "TRUSTEDPATHS"
                                           (trustedpaths-spec workdir))
                 (setf engine (uiop:launch-program
                               (hosted-engine-command binary "-norc" "-q" "-l"
                                     (namestring path))
                               :output nil :error-output nil))
                 ;; The engine loads the bootstrap + runtime and enters
                 ;; the protocol server loop.
                 (is (alfe.protocol.file:wait-for-status-prefix
                      session "READY" :timeout 60))
                 ;; 1. a form that signals.
                 (alfe.protocol.file:send-stdin session "(no_such_function 1)")
                 (multiple-value-bind (ok elapsed last)
                     (alfe.protocol.file:wait-for-status-prefix
                      session "DONE 1" :timeout 30)
                   (declare (ignore elapsed))
                   (is (not (null ok)))
                   (is (search "FAIL" last)
                       "a signalling form must publish DONE 1 FAIL, got ~S"
                       last))
                 (let ((stderr (alfe.protocol.file:read-file-as-string
                                (alfe.protocol.file:protocol-session-stderr-path
                                 session))))
                   (is (search "ERROR protocol request 1" stderr))
                   (is (search "NO_SUCH_FUNCTION" stderr)))
                 ;; 2. a form that works is unaffected: OK, and it prints.
                 (alfe.protocol.file:send-stdin session "(print (= 1 1))")
                 (multiple-value-bind (ok elapsed last)
                     (alfe.protocol.file:wait-for-status-prefix
                      session "DONE 2" :timeout 30)
                   (declare (ignore elapsed))
                   (is (not (null ok)))
                   (is (search "OK" last)))
                 (let ((stdout (alfe.protocol.file:read-file-as-string
                                (alfe.protocol.file:protocol-session-stdout-path
                                 session))))
                   (is (search "T" stdout)))
                 (alfe.protocol.file:send-control session :shutdown)
                 (alfe.protocol.file:wait-for-status session "STOPPED"
                                                     :timeout 30))
            (when engine
              (ignore-errors (uiop:terminate-process engine :urgent t))
              (ignore-errors (uiop:wait-process engine)))
            (delete-workdir workdir))))))

;;; --- the two shadow paths must frame output alike --------------------
;;;
;;; The emitted bridge probes the host's defun for `&rest' and installs
;;; either VARIADIC shadows (BricsCAD, and clautolisp) or keeps the
;;; bootstrap's FIXED-ARITY (obj file) shadows plus the walk-rewriting
;;; normalize (AutoCAD, whose defun has no &rest). Only the first path
;;; is reachable on a host that has &rest -- which is how the second
;;; kept the framing bug alfe-princ-prin1-spurious-newlines fixed for
;;; the first: princ terminated the line ("a<nl>b<nl>" for two princ)
;;; and print ended with a newline instead of the documented trailing
;;; space. pjb asked for the two CADs to be compared; this compares
;;; them by BYTES, with :assume-no-rest-p selecting the AutoCAD path on
;;; a host that does support &rest.

(defun %hosted-engine-miss-record (session engine elapsed)
  "The status entry DRIVE-HOSTED-ENGINE records when a request's DONE
line was not seen in time: the status that IS current, then whether
stdin.txt still holds the unread request, whether ENGINE is alive, and
the ELAPSED seconds of the wait, e.g.
\"READY 0 [miss: stdin-present=yes engine-alive=yes elapsed=30.1s]\".
The status comes first so prefix checks such as \" OK\" / \" FAIL\" read
it unchanged."
  (format nil "~A [miss: stdin-present=~:[no~;yes~] engine-alive=~:[no~;yes~] elapsed=~,1Fs]"
          (or (alfe.protocol.file:read-current-status session) "(timeout)")
          (probe-file (alfe.protocol.file:protocol-session-stdin-path session))
          (and engine (ignore-errors (uiop:process-alive-p engine)))
          (or elapsed 0)))

(defun drive-hosted-engine (binary forms &key assume-no-rest-p dialect
                                              (explicit-no-rest-p t)
                                              prepare-shutdown-p
                                              (done-timeout 30)
                                              open-write-ccs
                                              open-write-arg
                                              forms-fn)
  "Host the emitted run-common.lsp in a clautolisp subprocess, send
FORMS one at a time, and return (values statuses stdout stderr
engine-diagnostics). STATUSES holds the DONE line of each request in
order; ENGINE-DIAGNOSTICS is what the ENGINE wrote on its own stderr,
which is where clautolisp puts the dialect-portability warnings.

DIALECT names the target the run-common.lsp is emitted for.
EXPLICIT-NO-REST-P NIL passes no :assume-no-rest-p at all, so the
emitter's own default — the target — decides the shadow path.
FORMS-FN, a function of the workdir called once the session exists and
before the engine starts, returns the forms to send instead of FORMS —
for a test that has to stage files of its own next to the session.
DONE-TIMEOUT is how long each request's DONE line is waited for: a test
that sends a form expected never to complete gives a short one.
OPEN-WRITE-CCS is emitted as *ALFE-OPEN-WRITE-CCS*, OPEN-WRITE-ARG as
*ALFE-OPEN-WRITE-ARG*. The subprocess uses a private registry store, so its
LOGFILEMODE/LOGFILEPATH changes cannot reopen another concurrent test
process's log through the shared Windows registry."
  (let ((workdir (make-test-workdir (if assume-no-rest-p
                                        "hosted-norest"
                                        "hosted-rest")))
        (engine nil)
        (previous-trustedpaths nil)
        (previous-registry (uiop:getenv "CLAUTOLISP_REGISTRY_FILE")))
    (unwind-protect
         (multiple-value-bind (session path)
             (emit-run-common-with-real-runtime
              workdir
              :dialect dialect
              :open-write-ccs open-write-ccs
              :open-write-arg open-write-arg
              :assume-no-rest-p assume-no-rest-p
              :explicit-no-rest-p explicit-no-rest-p)
           ;; Declare alfe's own staged runtime trusted before starting
           ;; the engine, the way an invocation of the tool does it.
           (setf previous-trustedpaths
                 (set-environment-variable "TRUSTEDPATHS"
                                           (trustedpaths-spec workdir)))
           (setf previous-registry
                 (set-environment-variable
                  "CLAUTOLISP_REGISTRY_FILE"
                  (namestring (merge-pathnames "registry.sexp" workdir))))
           (setf engine (uiop:launch-program
                         (hosted-engine-command binary "-norc" "-q" "-l" (namestring path))
                         :output nil
                         :error-output (merge-pathnames "engine-stderr.txt"
                                                        workdir)))
           (unless (alfe.protocol.file:wait-for-status-prefix
                    session "READY" :timeout 60)
             (error "the hosted engine never reached READY"))
           (when forms-fn
             (setf forms (funcall forms-fn workdir)))
           (let ((statuses '()))
             (loop for form in forms
                   for i from 1
                   do (alfe.protocol.file:send-stdin session form)
                      (multiple-value-bind (ok elapsed last)
                          (alfe.protocol.file:wait-for-status-prefix
                           session (format nil "DONE ~D" i) :timeout done-timeout)
                        ;; A DONE line can be overwritten before the
                        ;; poll sees it -- a quit publishes DONE n QUIT
                        ;; and then STOPPED at once -- so on a miss
                        ;; record the status that IS there rather than a
                        ;; bare "(timeout)", which would hide a
                        ;; legitimate terminal state. A miss also says
                        ;; whether the request is still unread in
                        ;; stdin.txt, whether the engine is alive, and
                        ;; how long the wait lasted: a stall before
                        ;; RUNNING is otherwise indistinguishable from a
                        ;; lost request (hosted-engine-first-request-stall).
                        (push (if ok
                                  last
                                  (%hosted-engine-miss-record
                                   session engine elapsed))
                              statuses)))
             (let ((out (alfe.protocol.file:read-file-as-string
                         (alfe.protocol.file:protocol-session-stdout-path
                          session)))
                   (err (alfe.protocol.file:read-file-as-string
                         (alfe.protocol.file:protocol-session-stderr-path
                          session))))
               (if prepare-shutdown-p
                   (alfe.protocol.file::prepare-cad-shutdown session :timeout 10)
                   (progn
                     (alfe.protocol.file:send-control session :shutdown)
                     (alfe.protocol.file:wait-for-status session "STOPPED"
                                                        :timeout 30)))
               (ignore-errors (uiop:wait-process engine))
               (values (nreverse statuses) out err
                       (let ((p (merge-pathnames "engine-stderr.txt"
                                                 workdir)))
                         (if (probe-file p)
                             (alfe.protocol.file:read-file-as-string p)
                             ""))))))
      (when engine
        (ignore-errors (uiop:terminate-process engine :urgent t))
        (ignore-errors (uiop:wait-process engine)))
      (set-environment-variable "TRUSTEDPATHS"
                                (or previous-trustedpaths ""))
      (set-environment-variable "CLAUTOLISP_REGISTRY_FILE"
                                (or previous-registry ""))
      (delete-workdir workdir))))

(defun without-returns (string)
  "STRING with every #\\Return dropped: write-line ends a line with CRLF
on MS-Windows and LF elsewhere, and this comparison is about the
FRAMING the shadows add, not about the host's line terminator."
  (remove #\Return string))

(test protocol-shadow-paths-agree-on-framing-and-failure
  "Acceptance for the AutoCAD half: the fixed-arity shadows must frame
output exactly as the variadic ones do -- (princ x) adds nothing,
(print x) is a leading newline + the value + a trailing SPACE, and
(princ) alone is a bare newline -- and a signalling form must fail on
both paths. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary))
        (forms (list "(print (= 1 1))" "(princ 42)" "(princ)"
                     "(print \"s\")" "(no_such_function 1)")))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; shadow-path comparison skipped.")
        (multiple-value-bind (rest-status rest-out rest-err)
            (drive-hosted-engine binary forms)
          (multiple-value-bind (norest-status norest-out norest-err)
              (drive-hosted-engine binary forms :assume-no-rest-p t)
            ;; The documented framing, spelled out once.
            (let ((expected (concatenate 'string
                                         (string #\Newline) "T "
                                         "42"
                                         (string #\Newline)
                                         (string #\Newline) "\"s\" ")))
              (is (string= expected (without-returns rest-out))
                  "variadic path framing: ~S" rest-out)
              (is (string= expected (without-returns norest-out))
                  "fixed-arity path framing: ~S" norest-out))
            (is (string= (without-returns rest-out)
                         (without-returns norest-out))
                "the two shadow paths must produce the same bytes")
            ;; Four good forms, then the signalling one: OK, OK, OK, OK, FAIL.
            (dolist (statuses (list rest-status norest-status))
              (is (= 5 (length statuses)))
              (is (every (lambda (s) (search " OK" s)) (butlast statuses)))
              (is (search " FAIL" (car (last statuses)))
                  "a signalling form must fail on both paths, got ~S"
                  (car (last statuses))))
            (is (search "NO_SUCH_FUNCTION" rest-err))
            (is (search "NO_SUCH_FUNCTION" norest-err)))))))

;;; --- code alfe does not rewrite must keep the native primitives --------
;;;
;;; alfe-autocad-fixed-arity-output-shadows. On AutoCAD (no &rest) alfe
;;; used to REPLACE princ / print / prin1 with fixed 2-argument shadows and
;;; made them usable by padding the calls in the text IT loads. Code that
;;; does not go through that normaliser -- a VLX or FAS, a file loaded with
;;; the native LOAD, a reactor -- then called (princ X) on the 2-argument
;;; shadow and failed with "too few arguments" (SCHMS+ under EPURE on
;;; AutoCAD 2022: the error was swallowed by a vl-catch-all-apply around a
;;; reactor callback, and the work silently lost). The primitives are now
;;; left alone on that path; the normaliser rewrites alfe's own calls onto
;;; alfe-owned functions instead.

(defparameter +native-output-source+
  (format nil "~{~A~%~}"
          '("(defun native-hello () (princ \"hello\") (princ) 'done)"
            "(defun native-all ()"
            "  (princ) (princ \"a\") (print) (print \"c\") (prin1) (prin1 \"d\")"
            "  (prompt \"e\") (terpri)"
            "  (mapcar 'princ '(1 2)) (apply 'print '(3))"
            "  'done-all)"
            ;; The FILE argument. A real descriptor: AutoCAD 2022 itself
            ;; rejects an explicit NIL one (\"type d'argument incorrect: FILE
            ;; nil\", measured), so native code never passes it.
            "(defun native-file (/ p f l)"
            "  (setq p (vl-filename-mktemp \"alfe\" nil \".txt\"))"
            "  (setq f (open p \"w\"))"
            "  (princ \"b\" f) (prin1 \"d\" f) (print 'c f)"
            "  (close f)"
            "  (setq f (open p \"r\")) (setq l (read-line f)) (close f)"
            "  (vl-file-delete p)"
            "  (if (= l (strcat \"b\" (chr 34) \"d\" (chr 34))) 'done-file l))"))
  "A file that calls every documented arity of the output primitives, the
way compiled or natively loaded code does: alfe loads it with the NATIVE
load, so none of its calls is rewritten. Every call is one AutoCAD 2022
accepts natively (run there on 2026-11-04).")

(defun %native-output-run (binary assume-no-rest-p)
  "Drive a hosted engine on the shadow path ASSUME-NO-REST-P selects: load
+NATIVE-OUTPUT-SOURCE+ with the native LOAD (vl-catch-all-apply 'load keeps
the call opaque to alfe's normaliser, as a VLX's internal calls are), define
another function from a string at run time, call both, and report. Returns
(values statuses stdout stderr)."
  (drive-hosted-engine
   binary nil
   :assume-no-rest-p assume-no-rest-p
   :forms-fn
   (lambda (workdir)
     (let ((file (merge-pathnames "native-output.lsp" workdir)))
       (with-open-file (out file :direction :output
                                 :if-exists :supersede
                                 :if-does-not-exist :create
                                 :external-format :utf-8)
         (write-string +native-output-source+ out))
       (list
        (format nil "(setq lr (vl-catch-all-apply (quote load) (list ~S)))"
                (substitute #\/ #\\ (namestring file)))
        ;; Defined from a string read at run time: the normaliser only ever
        ;; sees the string.
        "(eval (read \"(defun native-late () (princ \\\"x\\\") (print 'y) (prin1 \\\"z\\\") 'done-late)\"))"
        (concatenate
         'string
         "(foreach f '(native-hello native-all native-file native-late)"
         " (setq r (vl-catch-all-apply f nil))"
         ;; A leading newline: on the &rest path the shadows capture the
         ;; functions' own output, which does not end its line.
         " (princ (strcat \"\\nNATIVE \" (vl-symbol-name f) \" \""
         " (if (vl-catch-all-error-p r) (strcat \"ERROR \" (vl-catch-all-error-message r))"
         " (vl-prin1-to-string r)) \"\\n\")))")
        ;; Which functions the path left as the CAD's own.
        (concatenate
         'string
         "(foreach f '(princ print prin1 prompt terpri)"
         " (princ (strcat \"\\nTYPE \" (vl-symbol-name f) \" \""
         " (vl-prin1-to-string (type (eval f))))))")
        ;; alfe's own output still reaches its stream, framed as before.
        "(progn (princ \"\\n\") (princ \"P\") (princ \"Q\") (print 1) (prin1 \"R\") (terpri) (prompt \"S\") (princ))")))))

(test protocol-native-code-keeps-the-output-primitives
  "Acceptance for alfe-autocad-fixed-arity-output-shadows: on the no-&rest
path (*ALFE-ASSUME-NO-REST* T, the one AutoCAD takes), functions alfe did
not rewrite -- loaded with the native LOAD, or defined from a string at run
time -- call (princ), (princ X), (princ X F), (print), (print X),
(print X F), (prin1), (prin1 X), (prin1 X F), (prompt X), (terpri),
(mapcar 'princ ...) and (apply 'print ...) without error, the FILE ones
writing to their file, because princ / print / prin1 / prompt / terpri are the
CAD's own SUBRs there; and alfe's own output still reaches
protocol/stdout.txt with the same bytes on both paths. The variadic path
keeps its shadows (USUBRs) and runs the same code too. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; native-code output test skipped.")
        (multiple-value-bind (norest-status norest-out norest-err)
            (%native-output-run binary t)
          (multiple-value-bind (rest-status rest-out rest-err)
              (%native-output-run binary nil)
            (dolist (run (list (list "no-&rest" norest-status norest-out norest-err)
                               (list "&rest" rest-status rest-out rest-err)))
              (destructuring-bind (name statuses out err) run
                (is (and (= 5 (length statuses))
                         (every (lambda (s) (search " OK" s)) statuses))
                    "~A: every request must succeed: ~S~%~A" name statuses err)
                (is (equal '("NATIVE-HELLO DONE" "NATIVE-ALL DONE-ALL"
                             "NATIVE-FILE DONE-FILE" "NATIVE-LATE DONE-LATE")
                           (%prefixed-lines "NATIVE " out))
                    "~A: code alfe did not rewrite must run: ~S" name out)))
            (is (equal '("PRINC SUBR" "PRINT SUBR" "PRIN1 SUBR"
                         "PROMPT SUBR" "TERPRI SUBR")
                       (%prefixed-lines "TYPE " norest-out))
                "no-&rest: alfe must leave the primitives alone: ~S" norest-out)
            (is (equal '("PRINC USUBR" "PRINT USUBR" "PRIN1 USUBR"
                         "PROMPT USUBR" "TERPRI USUBR")
                       (%prefixed-lines "TYPE " rest-out))
                "&rest: the variadic shadows stay: ~S" rest-out)
            ;; The last request: alfe's own output, framed alike on both
            ;; paths -- "PQ", (print 1) = newline "1 ", "\"R\"", terpri,
            ;; prompt's own line, (princ) = newline.
            (let ((expected (format nil "PQ~%1 \"R\"~%S~%~%")))
              (is (search expected (without-returns norest-out))
                  "no-&rest framing: ~S" norest-out)
              (is (search expected (without-returns rest-out))
                  "&rest framing: ~S" rest-out)))))))

;;; --- the CAD-side runtime must be dialect-clean for its target -------
;;;
;;; pjb, 2026-09-25: the point of the dialect warnings is to CORRECT the
;;; code with a specific alternative for the corresponding CAD. So they
;;; are a gate, not decoration. clautolisp emits them (autolisp-spec
;;; ch.25) for any construct the named target lacks, and it is the only
;;; AutoLISP engine that can run alfe's CAD-side sources, so it is the
;;; only instrument that can audit them.
;;;
;;; Emitted for a declared CAD target, alfe's bootstrap + runtime +
;;; bridge must provoke NO portability warning: every construct the
;;; target lacks has to be behind the alternative for that target. The
;;; `&rest' shadows are the worked example -- BricsCAD takes them,
;;; AutoCAD gets the fixed-arity shadows plus the normalize walk, and
;;; the emitter now chooses by target instead of only probing the host
;;; (a clautolisp engine accepts `&rest' in EVERY dialect: it warns and
;;; runs on, so the probe alone answered for the wrong CAD).
;;;
;;; A neutral profile (strict / clautolisp / lax) is deliberately NOT
;;; asserted here: with no product declared there is no alternative to
;;; select, so alfe probes the host, and the resulting warnings are a
;;; true statement about a construct that is guarded at run time.

(defun dialect-warning-lines (text)
  "Every bracket-tagged diagnostic line in TEXT. Nothing is exempted:
the SECURELOAD notices about alfe's staged runtime are dealt with by
exporting TRUSTEDPATHS before the engine starts (TRUSTEDPATHS-SPEC),
which is how an invocation of the tool declares that directory
trusted, so their reappearance is a finding too."
  (remove-if-not
   (lambda (line)
     (let ((trimmed (string-left-trim " " line)))
       (and (plusp (length trimmed))
            (char= #\[ (char trimmed 0)))))
   (uiop:split-string (without-returns text) :separator '(#\Newline))))

(test protocol-cad-runtime-is-dialect-clean-for-its-target
  "Acceptance: emitted for --dialect bricscad or --dialect autocad, the
CAD-side runtime provokes no dialect-portability warning from the
engine -- alfe's own AutoLISP stays inside what the declared CAD has.
Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; dialect audit skipped.")
        (dolist (dialect '("bricscad" "autocad"))
          (multiple-value-bind (statuses out err engine-diagnostics)
              (drive-hosted-engine binary (list "(princ 1)")
                                   :dialect dialect
                                   :explicit-no-rest-p nil)
            (declare (ignore out err))
            (is (search " OK" (first statuses))
                "~A: the engine must answer a request" dialect)
            (let ((warnings (dialect-warning-lines engine-diagnostics)))
              (is (null warnings)
                  "~A: alfe's CAD-side runtime is not portable to its own ~
target; each line names the construct needing an alternative:~%~{  ~A~%~}"
                  dialect warnings)))))))


;;; --- the CAD-side runtime must not need an ERROR function ------------
;;;
;;; alfe-autocad-error-primitive-masks-load-failure. The source loader
;;; assembled a precise diagnostic -- inner pathname, line, column, form
;;; start, nested load stack -- and then re-signalled it with
;;; (error msg). `error' is NOT an AutoLISP function: the autolisp-spec
;;; documents none (only vl-exit-with-error, VLX-scoped), BricsCAD and
;;; clautolisp provide one as an extension, AutoCAD does not. So on
;;; AutoCAD the rethrow itself failed with "no function definition:
;;; ERROR", which REPLACED the real diagnostic; and because an
;;; undefined-function error is signalled while resolving the symbol, it
;;; escapes vl-catch-all-apply, so the failure could even be published
;;; as a success. Two SCHME+ AutoCAD jobs hit it on their first nested
;;; tu:load while the BricsCAD jobs passed.
;;;
;;; A clautolisp host HAS `error', so it cannot show the AutoCAD symptom
;;; by running. Two tests instead: the emitted text must contain no call
;;; at all (which is the property AutoCAD needs), and the replacement
;;; raise must still carry a loader diagnostic end to end and still
;;; deliver a quit.

(test protocol-emitted-runtime-never-calls-error
  "The emitted CAD-side runtime -- run-common.lsp AND the bootstrap and
protocol runtime it stages -- must contain no `(error ' call but ONE: the
one in alfe-error, guarded by (= (type error) 'SUBR) and a trial call
that keeps its message (BricsCAD's drops it). That is
the mechanical form of `no reachable dependency on an undefined ERROR
function': AutoCAD has none, a call that is never made cannot mask a
diagnostic, and the guarded call is never made where ERROR is not a
function (alfe-runtime-raise-says-division-by-zero)."
  (let ((workdir (make-test-workdir "no-error-call")))
    (unwind-protect
        (multiple-value-bind (session path)
            (emit-run-common-with-real-runtime workdir)
          (dolist (file (list path
                              (alfe.protocol.file:protocol-session-bootstrap-lsp-staged
                               session)
                              (alfe.protocol.file:protocol-session-runtime-lsp-staged
                               session)))
            (let* ((text (alfe.protocol.file:read-file-as-string file))
                   (guarded "(if (and (= (type error) 'SUBR)
           (= (vl-catch-all-error-message
               (vl-catch-all-apply 'error (list \"alfe-error-keeps-message\")))
              \"alfe-error-keeps-message\"))
    (error alfe--msg))")
                   (allowed (search guarded text))
                   (pos (loop for start = 0 then (1+ hit)
                              for hit = (search "(error " text :start2 start)
                              while hit
                              unless (and allowed
                                          (< allowed hit (+ allowed (length guarded))))
                                return hit)))
              (is (null pos)
                  "~A calls ERROR at offset ~A: ~S"
                  (file-namestring file) pos
                  (when pos (subseq text pos (min (length text) (+ pos 70)))))))
          ;; The replacement must be there, and be the bootstrap's.
          (let ((boot (alfe.protocol.file:read-file-as-string
                       (alfe.protocol.file:protocol-session-bootstrap-lsp-staged
                        session))))
            (is (search "(defun autolisp-raise (alfe--msg)" boot))
            (is (search "(defun alfe-error (alfe--msg / *AUTOLISP-WARN-OUT-OF-DIALECT*)" boot))
            ;; ... and its one ERROR call is the guarded one.
            (is (search "(if (and (= (type error) 'SUBR)
           (= (vl-catch-all-error-message
               (vl-catch-all-apply 'error (list \"alfe-error-keeps-message\")))
              \"alfe-error-keeps-message\"))
    (error alfe--msg))" boot))))
      (delete-workdir workdir))))

(test protocol-loader-failure-reports-its-diagnostic-without-error
  "Acceptance, hosted: with no `error' call left in the runtime, a
failure raised by the source loader inside a loaded file still reaches
alfe as a FAILED request carrying the inner pathname, the line and the
original text -- and (quit) still stops the engine cleanly, which is the
other thing the old (error *AUTOLISP_QUIT_SIGNAL*) did. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; loader-diagnostic test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((outer (merge-pathnames "outer.lsp" workdir)))
                 (with-open-file (out outer :direction :output
                                            :if-exists :supersede
                                            :if-does-not-exist :create
                                            :external-format :utf-8)
                   ;; Line 2 asks for a file that is not there: the
                   ;; loader raises, through autolisp-raise, with the
                   ;; source-aware framing around it.
                   (format out ";; outer~%(load \"/nonexistent-file-xyz\")~%"))
                 (list (format nil "(load ~S)" (namestring outer))
                       "(princ 7)"
                       "(quit)"))))
          (is (= 3 (length statuses)))
          ;; 1. the loader's failure, reported with its diagnostic.
          (is (search " FAIL" (first statuses))
              "a loader failure must be reported, got ~S" (first statuses))
          (is (search "outer.lsp" stderr)
              "the diagnostic must name the loaded file: ~S" stderr)
          (is (search "nonexistent-file-xyz" stderr)
              "the diagnostic must carry the original text: ~S" stderr)
          (is (not (search "no function definition" stderr))
              "the runtime must not reach for ERROR: ~S" stderr)
          ;; 2. the session is still usable after a reported failure.
          (is (search " OK" (second statuses)))
          (is (search "7" stdout))
          ;; 3. (quit) is a quit, not an error. The loop publishes
          ;; DONE n QUIT and then STOPPED immediately, so either is the
          ;; right answer; what must NOT appear is FAIL, which is what a
          ;; quit raised through a missing ERROR would have produced.
          (is (or (search " QUIT" (third statuses))
                  ;; a miss record starts with the current status.
                  (eql 0 (search "STOPPED" (third statuses))))
              "(quit) must quit, got ~S" (third statuses))
          (is (not (search " FAIL" (third statuses)))
              "(quit) must not be reported as a failure: ~S"
              (third statuses))))))

;;; --- every form of a loaded file runs, and its failure is reported ----
;;;
;;; alfe-cad-source-loader-drops-a-second-form-on-a-line. The CAD-side
;;; read loop accumulated lines until the text scanned as balanced and
;;; then called READ on the whole buffer. READ returns the FIRST form
;;; only, and the buffer was cleared straight after -- so every later
;;; form on the same line was discarded in silence. Two forms on a line
;;; is ordinary AutoLISP: (princ "x")(princ "y") printed only x, and
;;; (setq a 1)(setq b 2) left b unbound, with no diagnostic and DONE OK.
;;;
;;; That is also what made a failure in a loaded file look swallowed: the
;;; form that would have failed was the second on its line and never
;;; ran. (This was first filed as
;;; alfe-eval-request-form-reenters-its-own-temp-file, a misdiagnosis --
;;; the override's fixed temp filename is not re-entered in practice,
;;; because the loader routes a nested (load …) through
;;; autolisp-eval-load-form, which uses no temp file.)

(test protocol-alfe-load-reads-a-non-ascii-file
  "accoreconsole-deported-load-highbyte: alfe-load reads a .lsp whose
string literal carries a non-ASCII byte, rewrites its calls to the alfe-*
operators, and evaluates them DIRECTLY -- so the byte-decoded string never
round-trips through a native (load) that would choke on some backends. The
hosted clautolisp engine confirms alfe-load SUCCEEDS (status OK, not a
`division par zero' or decode failure) and binds the variable. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; alfe-load non-ASCII test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((f (merge-pathnames "encp-hi.lsp" workdir)))
                 ;; (setq ENCSRC "A<U+00E9>Z") written as raw UTF-8 bytes
                 ;; (e-acute = C3 A9), valid under the clautolisp dialect's
                 ;; UTF-8 source default.
                 (with-open-file (out f :direction :output
                                        :if-exists :supersede
                                        :if-does-not-exist :create
                                        :element-type '(unsigned-byte 8))
                   (dolist (b '(40 115 101 116 113 32 69 78 67 83 82 67 32
                                34 65 195 169 90 34 41))
                     (write-byte b out)))
                 (list (format nil "(alfe-load ~S)" (namestring f))
                       (concatenate 'string
                                    "(princ (if (and (boundp (quote ENCSRC))"
                                    " ENCSRC) \"ENCSRC-OK\" \"ENCSRC-UNSET\"))")))))
          (is (search " OK" (first statuses))
              "alfe-load of a non-ASCII file must succeed, got ~S"
              (first statuses))
          (is (search " OK" (second statuses)))
          (is (search "ENCSRC-OK" (without-returns stdout))
              "alfe-load must set ENCSRC from the loaded file: ~S" stdout)
          (is (string= "" stderr))))))

;;; --- a caught error with a NIL message (AutoCAD) -----------------------
;;;
;;; alfe-cad-nil-catch-all-message. AutoCAD 2022 answers NIL from
;;; vl-catch-all-error-message for some caught errors (vl-exit-with-error
;;; outside a VLX); BricsCAD and clautolisp always give a string. These
;;; tests make the hosted clautolisp answer NIL the way AutoCAD does: the
;;; request evaluator used to take the NIL message for "no error" and
;;; report the failed request DONE OK.

(defparameter +nil-catch-all-message-form+
  "(defun vl-catch-all-error-message (e) nil)"
  "AutoLISP that makes the hosted clautolisp answer NIL for the message
of every caught error, as AutoCAD does for some.")

(test protocol-nil-catch-all-message-request-fails
  "A failing -x request on a host whose caught-error message is NIL is
reported FAIL with the fixed text, not DONE OK. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; NIL-message test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary
             (list +nil-catch-all-message-form+
                   "(/ 1 0)"
                   "(princ 7)")
             :assume-no-rest-p t)
          (is (= 3 (length statuses)) "statuses: ~S" statuses)
          (is (search " OK" (first statuses))
              "the override must load: ~S ~S" statuses stderr)
          (is (search " FAIL" (second statuses))
              "a failing request must FAIL, not report OK: ~S" statuses)
          (is (search "the engine supplied no message" stderr)
              "the failure must carry the fixed text: ~S" stderr)
          ;; The session survives the failure.
          (is (search " OK" (third statuses)) "statuses: ~S" statuses)
          (is (search "7" (without-returns stdout)) "stdout: ~S" stdout)))))

(test protocol-nil-catch-all-message-load-fails
  "A form that fails inside a loaded file, on a host whose caught-error
message is NIL, makes the load FAIL and stops it there. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; NIL-message load test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :assume-no-rest-p t
             :forms-fn
             (lambda (workdir)
               (let ((f (merge-pathnames "nil-message.lsp" workdir)))
                 (with-open-file (out f :direction :output
                                        :if-exists :supersede
                                        :if-does-not-exist :create)
                   (format out ";; fails on line 3~%(setq nilmsg-before 1)~%(/ 1 0)~%(setq nilmsg-after 1)~%"))
                 (list +nil-catch-all-message-form+
                       (format nil "(load ~S)" (namestring f))
                       (concatenate 'string
                                    "(princ (if (and (boundp (quote nilmsg-after))"
                                    " nilmsg-after) \"AFTER-SET\" \"AFTER-UNSET\"))")))))
          (is (= 3 (length statuses)) "statuses: ~S" statuses)
          (is (search " OK" (first statuses))
              "the override must load: ~S ~S" statuses stderr)
          (is (search " FAIL" (second statuses))
              "a failing form in a loaded file must FAIL the load: ~S ~S"
              statuses stderr)
          (is (search "nil-message.lsp" stderr)
              "the diagnostic must name the loaded file: ~S" stderr)
          (is (search "the engine supplied no message" stderr)
              "the diagnostic must carry the fixed text: ~S" stderr)
          (is (search "AFTER-UNSET" (without-returns stdout))
              "the load must stop at the failing form: ~S" stdout)))))

;;; --- real literals reach the CAD with every digit --------------------
;;;
;;; alfe-cad-transport-rounds-reals. The emitted AUTOLISP-EVAL-REQUEST-FORM
;;; hands each form to the CAD's native LOAD through alfe-eval.lsp. It
;;; used to PRINT the form back (autolisp-readable-text, vl-princ-to-string
;;; per atom), and PRINC of a real keeps 6 significant digits on AutoCAD
;;; and 14 on BricsCAD: (setq a 1.5707963267948966) was evaluated as
;;; (setq a 1.5708). Now the source TEXT is written whenever the caller has
;;; it and no normaliser rewrote the form, and a form that must be printed
;;; goes through autolisp-form-source-text, which prints reals losslessly.
;;;
;;; clautolisp's own princ is lossless, so these tests make the hosted
;;; engine behave like AutoCAD: AUTOLISP-RENDER (the bootstrap's princ
;;; renderer) is redefined to keep 6 significant digits. With that stub the
;;; old code rounds every literal, and only the fix keeps them.

(defparameter +lossy-render-form+
  (concatenate 'string
               "(defun autolisp-render (obj / r)"
               " (if (= (type obj) 'REAL)"
               " (rtos obj 1 5)"
               " (progn (setq r (vl-catch-all-apply 'vl-princ-to-string (list obj)))"
               " (if (vl-catch-all-error-p r) \"<unprintable>\" r))))")
  "AutoLISP that makes the hosted clautolisp print a REAL the way
AutoCAD's PRINC does: 6 significant digits.")

(defun %autolisp-read-one (text)
  "The first object the clautolisp reader reads from TEXT; a real as
its double-float value."
  (let ((object (first (clautolisp.autolisp-reader:read-result-objects
                        (clautolisp.autolisp-reader:read-forms-from-string
                         text)))))
    (handler-case (clautolisp.autolisp-reader:real-object-value object)
      (error () object))))

(defun %prefixed-lines (prefix text)
  "The rest of every line of TEXT that starts with PREFIX, in order."
  (loop for line in (uiop:split-string (without-returns text)
                                       :separator (string #\Newline))
        when (and (>= (length line) (length prefix))
                  (string= prefix line :end2 (length prefix)))
          collect (subseq line (length prefix))))

(test protocol-form-source-text-prints-reals-losslessly
  "autolisp-form-source-text (the CAD-side printer for a form that has to
be written back as source) prints each real so that it reads back to the
SAME double -- 1.2345678901234, 1.5707963267948966, 1.0e-300, 1.0e300,
-0.0 (sign kept) and 3.0 (still a real) -- on an engine whose PRINC keeps
only 6 digits, as AutoCAD's does. The text is read back here with the
clautolisp reader and compared with EQL, which tells -0.0 from 0.0.
Strings, symbols, quotes and dotted pairs print as before. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary))
        (literals '("1.2345678901234" "1.5707963267948966" "1.0e-300"
                    "1.0e300" "-0.0" "3.0" "0.1" "-2.5e-7"
                    ;; Doubles that need 17 digits, rounded up and down at the
                    ;; 16th, negative, and with a borrow through zeros.
                    "0.30000000000000004" "-1.5707963267948966"
                    "9007199254740993.0e-3" "1.0000000000000002"
                    "0.99999999999999989" "123456789.12345679"
                    ;; Exponents AutoCAD's rtos cannot show, and the limits.
                    "3.1415926535897931e200" "-3.1415926535897931e-200"
                    "1.7976931348623157e308" "2.2250738585072014e-308")))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; source printer test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary
             (append
              (list +lossy-render-form+
                    ;; The stub is in force: PRINC-style rendering rounds.
                    "(princ (strcat \"PLAIN \" (autolisp-render (read \"1.5707963267948966\")) \"\\n\"))")
              (mapcar (lambda (literal)
                        (format nil "(princ (strcat \"SRC \" (autolisp-form-source-text (read ~S)) \"\\n\"))"
                                literal))
                      literals)
              (list
               "(princ (strcat \"FORM \" (autolisp-form-source-text (read \"(setq a 1.5707963267948966 s \\\"q\\\\\\\"x\\\" c (quote (k . 2.5)))\")) \"\\n\"))"
               "(princ (strcat \"NORM \" (autolisp-real-text-normalize \".5\") \" \" (autolisp-real-text-normalize \"-.5\") \" \" (autolisp-real-text-normalize \"3\") \" \" (autolisp-real-text-normalize \"3.\") \" \" (autolisp-real-text-normalize \"1E+00\") \" \" (autolisp-real-text-normalize \"2.5E-07\") \"\\n\"))"))
             :assume-no-rest-p nil)
          (let ((plain (%prefixed-lines "PLAIN " stdout))
                (printed (%prefixed-lines "SRC " stdout)))
            (is (every (lambda (s) (search " OK" s)) statuses)
                "every request must succeed: ~S ~S" statuses stderr)
            ;; The stub really rounds (otherwise this test proves nothing).
            (is (equal '("1.57080E+00") plain) "stub: ~S" plain)
            (is (= (length literals) (length printed))
                "one SRC line per literal: ~S" stdout)
            (loop for literal in literals
                  for text in printed
                  do (let ((expected (%autolisp-read-one literal))
                           (got (%autolisp-read-one text)))
                       (is (typep got 'double-float)
                           "~A printed as ~S, which reads as ~S"
                           literal text got)
                       (is (eql expected got)
                           "~A printed as ~S reads back as ~S"
                           literal text got)))
            ;; The sign of a zero is kept in the spelling.
            (is (member "-0.0" printed :test #'string=) "-0.0: ~S" printed)
            ;; Everything else prints as before; 2.5 keeps the (stub's)
            ;; plain spelling because that one reads back exactly.
            (is (equal (list "(SETQ A 1.5707963267948966E+00 S \"q\\\"x\" C (QUOTE (K . 2.50000E+00)))")
                       (%prefixed-lines "FORM " stdout))
                "form: ~S" stdout)
            (is (equal '("0.5 -0.5 3.0 3.0 1.0E+00 2.5E-07")
                       (%prefixed-lines "NORM " stdout))
                "normalize: ~S" stdout))))))

(defun %real-transport-run (binary assume-no-rest-p)
  "Host the emitted run-common.lsp with the 6-digit stub, count every
call of autolisp-form-source-text (the re-printer), load a file of real
literals, send real literals as protocol requests, and return
(values statuses stdout stderr)."
  (drive-hosted-engine
   binary nil
   :assume-no-rest-p assume-no-rest-p
   :forms-fn
   (lambda (workdir)
     (let ((f (merge-pathnames "rtx-literals.lsp" workdir)))
       (with-open-file (out f :direction :output :if-exists :supersede
                              :if-does-not-exist :create)
         (format out ";; real literals, read by the CAD-side loader~%~
(setq rtx-a 1.5707963267948966)~%~
(setq rtx-b 0.7853981633974483~%      rtx-n -0.0) (setq rtx-e 1.2345678901234)~%"))
       (list
        +lossy-render-form+
        ;; Count the re-prints: wrap the printer.
        (concatenate 'string
                     "(progn (setq *rtx-printed* 0)"
                     " (setq rtx-orig-fst autolisp-form-source-text)"
                     " (defun autolisp-form-source-text (obj)"
                     " (setq *rtx-printed* (1+ *rtx-printed*))"
                     " (rtx-orig-fst obj)))")
        (format nil "(load ~S)" (namestring f))
        ;; A protocol request (an -x form) with a literal of its own.
        "(setq rtx-d 1.5707963267948966)"
        ;; No re-print so far: every form above travelled as its text.
        "(princ (strcat \"PRINTED \" (itoa *rtx-printed*) \"\\n\"))"
        ;; A form with a 1-arg princ: the AutoCAD normaliser rewrites it,
        ;; and the padding is made in its TEXT, so it is not re-printed
        ;; either (alfe-normalised-form-reals-autocad).
        "(progn (setq rtx-c 5.497787143782138 rtx-m -0.0) (princ \"\"))"
        "(princ (strcat \"REPRINTED \" (if (> *rtx-printed* 0) \"yes\" \"no\") \"\\n\"))"
        (concatenate
         'string
         "(princ (strcat"
         " \"RTX A \" (if (= rtx-a (read \"1.5707963267948966\")) \"EXACT\" \"ROUNDED\")"
         " \" B \" (if (= rtx-b (read \"0.7853981633974483\")) \"EXACT\" \"ROUNDED\")"
         " \" D \" (if (= rtx-d (read \"1.5707963267948966\")) \"EXACT\" \"ROUNDED\")"
         " \" C \" (if (= rtx-c (read \"5.497787143782138\")) \"EXACT\" \"ROUNDED\")"
         " \" N \" (if (minusp (atan rtx-n -1.0)) \"NEG\" \"POS\")"
         " \" M \" (if (minusp (atan rtx-m -1.0)) \"NEG\" \"POS\")"
         " \"\\n\"))")
        ;; (rtos x 2 16) of the loaded 1.2345678901234: all its digits.
        ;; Trailing zeros depend on DIMZIN, so they are not compared.
        "(princ (strcat \"RTOS-E \" (rtos rtx-e 2 16) \"\\n\"))")))))

(test protocol-real-literals-reach-the-engine-exactly
  "Acceptance with a real AutoLISP engine whose PRINC keeps 6 digits
(AutoCAD's): real literals of a loaded file and of a protocol request
arrive exactly, on the variadic (BricsCAD) path AND the fixed-arity
(AutoCAD) path. No form is re-printed while its text is at hand -- the
re-printer is called zero times for the loaded file and the request --
not even the form the AutoCAD normaliser rewrites, which is padded in
its text (its literals, -0.0 included, still exact). (rtos x 2 16) of the loaded
1.2345678901234 gives back all its digits. Skipped when clautolisp-sbcl
is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; real transport test skipped.")
        (dolist (no-rest '(nil t))
          (multiple-value-bind (statuses stdout stderr)
              (%real-transport-run binary no-rest)
            (is (= 9 (length statuses)) "~:[variadic~;fixed-arity~]: ~S"
                no-rest statuses)
            (is (every (lambda (s) (search " OK" s)) statuses)
                "~:[variadic~;fixed-arity~]: every request must succeed: ~S ~S"
                no-rest statuses stderr)
            (is (equal '("0") (%prefixed-lines "PRINTED " stdout))
                "~:[variadic~;fixed-arity~]: the loaded file and the request must travel as text: ~S"
                no-rest stdout)
            ;; Only the AutoCAD path rewrites (princ ""), and it does so in
            ;; the text: no form is printed back on either path.
            (is (equal (list "no")
                       (%prefixed-lines "REPRINTED " stdout))
                "~:[variadic~;fixed-arity~]: ~S" no-rest stdout)
            (is (equal '("A EXACT B EXACT D EXACT C EXACT N NEG M NEG")
                       (%prefixed-lines "RTX " stdout))
                "~:[variadic~;fixed-arity~]: ~S" no-rest stdout)
            (let ((rtos (first (%prefixed-lines "RTOS-E " stdout))))
              (is (and rtos
                       (>= (length rtos) 15)
                       (string= "1.2345678901234" rtos :end2 15)
                       (every (lambda (ch) (char= ch #\0)) (subseq rtos 15)))
                  "~:[variadic~;fixed-arity~]: (rtos x 2 16) = ~S"
                  no-rest rtos)))))))

;;; --- -Efile-write forwarded to the CAD's OPEN ------------------------
;;;
;;; encoding-situations-cli-options section 6 point 5. alfe emits
;;; *ALFE-OPEN-WRITE-CCS* only when the CAD honours it (BricsCAD on
;;; Windows); the bootstrap then rewrites OPEN in alfe-loaded code into
;;; alfe-open*, which appends ",ccs=" to a plain "w"/"a" mode. Unset, OPEN
;;; is never rewritten -- the cons-identity guard.

(test protocol-emit-run-common-lsp-open-write-ccs
  "run-common.lsp carries (setq *ALFE-OPEN-WRITE-CCS* \"...\") when a ccs is
given, and does not mention the variable otherwise (NIL or an empty string)."
  (let ((workdir (make-test-workdir "emit-open-ccs")))
    (unwind-protect
         (let ((session (alfe.protocol.file:init-session workdir)))
           (let ((content (alfe.protocol.file:read-file-as-string
                           (alfe.protocol.file:emit-run-common-lsp
                            session :open-write-ccs "UTF-16LE"))))
             (is (search "(setq *ALFE-OPEN-WRITE-CCS* \"UTF-16LE\")" content)))
           (dolist (ccs '(nil ""))
             (let ((content (alfe.protocol.file:read-file-as-string
                             (alfe.protocol.file:emit-run-common-lsp
                              session :open-write-ccs ccs))))
               (is (not (search "ALFE-OPEN-WRITE-CCS" content))
                   "no ccs (~S) must emit no *ALFE-OPEN-WRITE-CCS*" ccs))))
      (delete-workdir workdir))))

(defun %file-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((v (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence v in)
      (coerce v 'list))))

(defun %drive-open-ccs (binary ccs outdir)
  "Host the real runtime with *ALFE-OPEN-WRITE-CCS* = CCS, alfe-load a file
that writes \"A\" with (open P \"w\") into OUTDIR/plain.txt and with an
explicit (open P \"w,ccs=UTF-8\") into OUTDIR/explicit.txt, then report
whether an OPEN form needs rewriting and whether alfe-rewrite-form keeps its
conses. Returns (values statuses stdout stderr)."
  (let ((plain (merge-pathnames "plain.txt" outdir))
        (explicit (merge-pathnames "explicit.txt" outdir)))
    (drive-hosted-engine
     binary nil
     :open-write-ccs ccs
     :forms-fn
     (lambda (workdir)
       (let ((user (merge-pathnames "user-open.lsp" workdir)))
         (with-open-file (out user :direction :output
                                   :if-exists :supersede
                                   :if-does-not-exist :create
                                   :external-format :utf-8)
           (format out "(setq f (open ~S \"w\"))~%(write-char 65 f)~%(close f)~%"
                   (namestring plain))
           (format out "(setq g (open ~S \"w,ccs=UTF-8\"))~%(write-char 65 g)~%(close g)~%"
                   (namestring explicit)))
         (list (format nil "(alfe-load ~S)" (namestring user))
               (concatenate 'string
                            "(princ (if (alfe-form-needs-rewrite-p"
                            " (quote (open \"x\" \"w\"))) \"NEEDS\" \"UNTOUCHED\"))")
               (concatenate 'string
                            "(progn (setq fm (quote (setq h (open \"x\" \"w\"))))"
                            " (princ (if (eq fm (alfe-rewrite-form fm))"
                            " \" SAME\" \" REBUILT\")))")))))))

(test protocol-alfe-load-forwards-open-write-ccs
  "Acceptance with the real bootstrap under a hosted clautolisp (which honours
,ccs=): with *ALFE-OPEN-WRITE-CCS* \"UTF-16LE\" a loaded (open P \"w\") writes
\"A\" as UTF-16LE (41 00, possibly after a BOM), while an explicit
\"w,ccs=UTF-8\" is left alone. Without it the same file writes the single
octet 41 and an OPEN form is neither flagged nor rebuilt. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; OPEN ccs forwarding test skipped.")
        (let ((outdir (make-test-workdir "open-ccs-out")))
          (unwind-protect
               (progn
                 ;; 1. forwarded
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-ccs binary "UTF-16LE" outdir)
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (is (member (%file-octets (merge-pathnames "plain.txt" outdir))
                               '((65 0) (255 254 65 0)) :test #'equal)
                       "(open P \"w\") must write UTF-16LE: ~S"
                       (%file-octets (merge-pathnames "plain.txt" outdir)))
                   (is (member (%file-octets (merge-pathnames "explicit.txt" outdir))
                               '((65) (239 187 191 65)) :test #'equal)
                       "an explicit ,ccs= must be left alone: ~S"
                       (%file-octets (merge-pathnames "explicit.txt" outdir)))
                   (is (search "NEEDS" (without-returns stdout)) "stdout ~S" stdout)
                   (is (search "REBUILT" (without-returns stdout)) "stdout ~S" stdout))
                 ;; 2. not forwarded: nothing rewritten
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-ccs binary nil outdir)
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (is (equal '(65) (%file-octets (merge-pathnames "plain.txt" outdir)))
                       "unset, (open P \"w\") must write the default: ~S"
                       (%file-octets (merge-pathnames "plain.txt" outdir)))
                   (is (search "UNTOUCHED" (without-returns stdout)) "stdout ~S" stdout)
                   (is (search "SAME" (without-returns stdout)) "stdout ~S" stdout)))
            (delete-workdir outdir))))))

;;; AutoCAD's half of -Efile-write: OPEN's third argument "utf8" (measured,
;;; AutoCAD 2022 at LISPSYS 1/2: UTF-8 without a BOM; at LISPSYS 0 any third
;;; argument is an error). alfe emits *ALFE-OPEN-WRITE-ARG*; alfe-open* passes
;;; it to a plain "w" or "a" only when alfe-lispsys-unicode-p, and warns once
;;; on the error channel otherwise. "a" "utf8" was measured 2026-10-08 (job
;;; 16998925786): it appends UTF-8, and no second BOM is ever written.

(test protocol-emit-run-common-lsp-open-write-arg
  "run-common.lsp carries (setq *ALFE-OPEN-WRITE-ARG* \"utf8\") when an arg is
given, and does not mention the variable otherwise."
  (let ((workdir (make-test-workdir "emit-open-arg")))
    (unwind-protect
         (let ((session (alfe.protocol.file:init-session workdir)))
           (is (search "(setq *ALFE-OPEN-WRITE-ARG* \"utf8\")"
                       (alfe.protocol.file:read-file-as-string
                        (alfe.protocol.file:emit-run-common-lsp
                         session :open-write-arg "utf8"))))
           (dolist (arg '(nil ""))
             (is (not (search "ALFE-OPEN-WRITE-ARG"
                              (alfe.protocol.file:read-file-as-string
                               (alfe.protocol.file:emit-run-common-lsp
                                session :open-write-arg arg))))
                 "no arg (~S) must emit no *ALFE-OPEN-WRITE-ARG*" arg)))
      (delete-workdir workdir))))

(defun %drive-open-arg (binary unicode-p outdir)
  "Host the real runtime with *ALFE-OPEN-WRITE-ARG* \"utf8\" and
alfe-lispsys-unicode-p answering UNICODE-P, then alfe-load a file that writes
\"A\" e-acute with a plain (open P \"w\") into OUTDIR/plain.txt, the same with
an unrewritten (apply 'open ...) into OUTDIR/ref.txt, and an e-acute with
(open P \"a\") into OUTDIR/app.txt. Returns (values statuses stdout stderr)."
  (drive-hosted-engine
   binary nil
   :open-write-arg "utf8"
   :forms-fn
   (lambda (workdir)
     (let ((user (merge-pathnames "user-open-arg.lsp" workdir)))
       (with-open-file (out user :direction :output
                                 :if-exists :supersede
                                 :if-does-not-exist :create
                                 :external-format :utf-8)
         (format out "(setq f (open ~S \"w\"))~%(write-char 65 f)~%(write-char 233 f)~%(close f)~%"
                 (namestring (merge-pathnames "plain.txt" outdir)))
         (format out "(setq h (apply 'open (list ~S \"w\")))~%(write-char 65 h)~%(write-char 233 h)~%(close h)~%"
                 (namestring (merge-pathnames "ref.txt" outdir)))
         (format out "(setq g (open ~S \"a\"))~%(write-char 233 g)~%(close g)~%"
                 (namestring (merge-pathnames "app.txt" outdir))))
       (list (if unicode-p
                 "(defun alfe-lispsys-unicode-p () T)"
                 "(defun alfe-lispsys-unicode-p () nil)")
             (format nil "(alfe-load ~S)" (namestring user)))))))

(test protocol-alfe-load-forwards-open-write-arg
  "Acceptance with the real bootstrap under a hosted clautolisp (which honours
OPEN's third argument): at LISPSYS 1/2 a loaded (open P \"w\") becomes
(open P \"w\" \"utf8\") and writes A e-acute as 41 C3 A9, and an (open P \"a\")
becomes (open P \"a\" \"utf8\") and appends e-acute as C3 A9, with no warning.
At LISPSYS 0 nothing is forwarded and one warning names LISPSYS. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; OPEN third-argument forwarding test skipped.")
        (let ((outdir (make-test-workdir "open-arg-out")))
          (unwind-protect
               (progn
                 ;; 1. LISPSYS 1/2: forwarded on "w" and on "a"
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-arg binary t outdir)
                   (declare (ignore stdout))
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (let ((plain (%file-octets (merge-pathnames "plain.txt" outdir)))
                         (app (%file-octets (merge-pathnames "app.txt" outdir))))
                     (is (equal '(65 195 169) plain)
                         "(open P \"w\") must write UTF-8 through \"utf8\": ~S" plain)
                     (is (equal '(195 169) app)
                         "(open P \"a\") must append UTF-8 through \"utf8\": ~S" app))
                   (is (not (search "-Efile-write" stderr)) "no warning: ~S" stderr))
                 ;; 2. LISPSYS 0: nothing forwarded, warned once
                 (delete-file (merge-pathnames "app.txt" outdir))
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-arg binary nil outdir)
                   (declare (ignore stdout))
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (is (equal (%file-octets (merge-pathnames "ref.txt" outdir))
                              (%file-octets (merge-pathnames "plain.txt" outdir)))
                       "at LISPSYS 0 (open P \"w\") must write the default")
                   (is (equal (rest (%file-octets (merge-pathnames "ref.txt" outdir)))
                              (%file-octets (merge-pathnames "app.txt" outdir)))
                       "at LISPSYS 0 (open P \"a\") must append in the default")
                   (is (search "-Efile-write: not forwarded, LISPSYS is" stderr)
                       "stderr ~S" stderr)
                   (is (= 1 (loop with start = 0
                                  for hit = (search "LISPSYS is" stderr :start2 start)
                                  while hit
                                  count t
                                  do (setf start (1+ hit))))
                       "the warning is given once: ~S" stderr)))
            (delete-workdir outdir))))))

;;; --- -Efile-write on every action -----------------------------------
;;;
;;; alfe-efile-write-not-applied-to-l-file (pjb 2026-10-08: "yes, apply
;;; -Efile-write to -l and -x too"). Until then only alfe-load rewrote OPEN;
;;; the -l file (sent as a (load ...) request and read by the deported
;;; loader), -x forms, --main and REPL input went through
;;; autolisp-eval-request-source, which never did. Now that function rewrites
;;; OPEN in the request's source TEXT, so the CAD still loads what the user
;;; wrote (alfe-cad-transport-rounds-reals) apart from the OPEN calls.

(defun %efw-out (outdir name)
  (namestring (merge-pathnames name outdir)))

(defun %drive-open-actions (binary outdir &key ccs arg unicode-p assume-no-rest-p dialect)
  "Host the real runtime with *ALFE-OPEN-WRITE-CCS* = CCS and
*ALFE-OPEN-WRITE-ARG* = ARG (alfe-lispsys-unicode-p answering UNICODE-P) and
write \"A\" e-acute through a plain (open P \"w\") from every kind of action:
a file given to -l (sent as alfe does, (load P), and read by the deported
loader) into l-w.txt, plus an e-acute appended with (open P \"a\") into
l-a.txt; a function that file defines, called as --main calls it, into
main-w.txt; an -x form into x-w.txt; a REPL request (wrapped in (print ...) as
the REPL does) into repl-w.txt; and, as the reference, an unrewritten
(apply 'open ...) into ref.txt. The engine's PRINC keeps 6 digits (as
AutoCAD's does) and the re-printer autolisp-form-source-text is counted, so
the result tells whether the source text was kept; alfe-open* is wrapped to
count its calls (OPENSTAR line). DIALECT is the run's --dialect: under
autocad-2022 the hosted clautolisp writes cp1252 by default, as AutoCAD does,
so a forwarded \"utf8\" shows in the octets. Returns (values statuses stdout
stderr)."
  (drive-hosted-engine
   binary nil
   :open-write-ccs ccs
   :open-write-arg arg
   :assume-no-rest-p assume-no-rest-p
   :dialect dialect
   :forms-fn
   (lambda (workdir)
     (let ((lfile (merge-pathnames "efw-plain-l.lsp" workdir)))
       (with-open-file (out lfile :direction :output
                                  :if-exists :supersede
                                  :if-does-not-exist :create
                                  :external-format :utf-8)
         ;; An OPEN call and a real literal in one form: the form is
         ;; rewritten, and its literal must still arrive with every digit.
         (format out "(progn (setq efw-r 1.5707963267948966)~%       (setq efw-f (open ~S \"w\")))~%(write-char 65 efw-f) (write-char 233 efw-f) (close efw-f)~%"
                 (%efw-out outdir "l-w.txt"))
         (format out "(setq efw-g (open ~S \"a\")) (write-char 233 efw-g) (close efw-g)~%"
                 (%efw-out outdir "l-a.txt"))
         (format out "(defun efw-main (/ m)~%  (setq m (open ~S \"w\"))~%  (write-char 65 m) (write-char 233 m) (close m) T)~%"
                 (%efw-out outdir "main-w.txt"))
         ;; Quoted OPEN calls are data: never rewritten.
         (format out "(setq efw-q '(open \"q\" \"w\") efw-q2 (quote (open \"q\" \"w\")))~%"))
       (list
        (if unicode-p
            "(defun alfe-lispsys-unicode-p () T)"
            "(defun alfe-lispsys-unicode-p () nil)")
        +lossy-render-form+
        (concatenate 'string
                     "(progn (setq *efw-printed* 0)"
                     " (setq efw-orig-fst autolisp-form-source-text)"
                     " (defun autolisp-form-source-text (obj)"
                     " (setq *efw-printed* (1+ *efw-printed*))"
                     " (efw-orig-fst obj)))")
        (concatenate 'string
                     "(progn (setq *efw-openstar* 0)"
                     " (setq efw-orig-open* alfe-open*)"
                     " (defun alfe-open* (args)"
                     " (setq *efw-openstar* (1+ *efw-openstar*))"
                     " (efw-orig-open* args)))")
        ;; -l
        (format nil "(load ~S)" (namestring lfile))
        "(princ (strcat \"PRINTED-L \" (itoa *efw-printed*) \"\\n\"))"
        ;; --main
        "(efw-main)"
        ;; -x
        (format nil "(progn (setq efw-xf (open ~S \"w\")) (write-char 65 efw-xf) (write-char 233 efw-xf) (close efw-xf) (setq efw-x 0.7853981633974483))"
                (%efw-out outdir "x-w.txt"))
        ;; REPL input, as backend-cad-common wraps it
        (format nil "(print (progn (setq efw-k (open ~S \"w\")) (write-char 65 efw-k) (write-char 233 efw-k) (close efw-k) 'done))"
                (%efw-out outdir "repl-w.txt"))
        ;; the reference: OPEN reached through APPLY of a quoted symbol
        (format nil "(progn (setq efw-h (apply 'open (list ~S \"w\"))) (write-char 65 efw-h) (write-char 233 efw-h) (close efw-h))"
                (%efw-out outdir "ref.txt"))
        (concatenate
         'string
         "(princ (strcat"
         " \"\\nEFW R \" (if (= efw-r (read \"1.5707963267948966\")) \"EXACT\" \"ROUNDED\")"
         " \" X \" (if (= efw-x (read \"0.7853981633974483\")) \"EXACT\" \"ROUNDED\")"
         " \" Q \" (vl-symbol-name (car efw-q)) \" \" (vl-symbol-name (car efw-q2))"
         " \"\\nOPENSTAR \" (itoa *efw-openstar*)"
         " \"\\n\"))"))))))

(defun %efw-octets (outdir name)
  (let ((p (merge-pathnames name outdir)))
    (and (probe-file p) (%file-octets p))))

(defun %count-occurrences (needle haystack)
  (loop with start = 0
        for hit = (search needle haystack :start2 start)
        while hit
        count t
        do (setf start (1+ hit))))

(defun %efw-clear (outdir)
  (dolist (name '("l-w.txt" "l-a.txt" "main-w.txt" "x-w.txt" "repl-w.txt" "ref.txt"))
    (let ((p (merge-pathnames name outdir)))
      (when (probe-file p) (delete-file p)))))

(defun %autolisp-string-literal (string)
  "STRING as an AutoLISP string literal on ONE line: backslash, double quote
and newline escaped."
  (with-output-to-string (out)
    (write-char #\" out)
    (loop for ch across string
          do (case ch
               (#\\ (write-string "\\\\" out))
               (#\" (write-string "\\\"" out))
               (#\Newline (write-string "\\n" out))
               (t (write-char ch out))))
    (write-char #\" out)))

(defparameter +efw-written-files+ '("l-w.txt" "main-w.txt" "x-w.txt" "repl-w.txt"))

(test protocol-open-write-arg-reaches-every-action
  "Acceptance, AutoCAD-style runtime (fixed-arity shadows) with
*ALFE-OPEN-WRITE-ARG* \"utf8\" under a hosted clautolisp: at LISPSYS 1/2 a plain
(open P \"w\") writes A e-acute as 41 C3 A9 from the -l file, from --main, from
an -x form and from a REPL request, and (open P \"a\") in the -l file appends
C3 A9, with no warning; at LISPSYS 0 every file is written like the
unrewritten reference and ONE warning names LISPSYS for the whole run. A
quoted (open ...) stays data, and the real literals of the -l file and of the
-x form arrive with every digit. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; -Efile-write on every action test skipped.")
        (let ((outdir (make-test-workdir "efw-arg-out")))
          (unwind-protect
               (progn
                 ;; 1. LISPSYS 1/2
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-actions binary outdir :arg "utf8" :unicode-p t
                                                        :assume-no-rest-p t
                                                        :dialect "autocad-2022")
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (dolist (name +efw-written-files+)
                     (is (equal '(65 195 169) (%efw-octets outdir name))
                         "~A: (open P \"w\") must write UTF-8 through \"utf8\": ~S"
                         name (%efw-octets outdir name)))
                   (is (equal '(195 169) (%efw-octets outdir "l-a.txt"))
                       "l-a.txt: (open P \"a\") must append UTF-8: ~S"
                       (%efw-octets outdir "l-a.txt"))
                   (is (not (equal '(65 195 169) (%efw-octets outdir "ref.txt")))
                       "the reference must NOT be forwarded: ~S"
                       (%efw-octets outdir "ref.txt"))
                   (is (not (search "-Efile-write" stderr)) "no warning: ~S" stderr)
                   (is (equal '("R EXACT X EXACT Q OPEN OPEN")
                              (%prefixed-lines "EFW " stdout))
                       "literals and quoted data: ~S" stdout)
                 (is (equal '("5") (%prefixed-lines "OPENSTAR " stdout))
                     "-l w, -l a, --main, -x and REPL each call alfe-open*: ~S" stdout)
                   (is (equal '("5") (%prefixed-lines "OPENSTAR " stdout))
                       "-l w, -l a, --main, -x and REPL each call alfe-open*: ~S" stdout)
                   ;; The -l file travelled as its text: not re-printed.
                   (is (equal '("0") (%prefixed-lines "PRINTED-L " stdout))
                       "the -l file must be rewritten in its text: ~S" stdout))
                 ;; 2. LISPSYS 0: nothing forwarded, one warning per run
                 (%efw-clear outdir)
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-actions binary outdir :arg "utf8" :unicode-p nil
                                                        :assume-no-rest-p t
                                                        :dialect "autocad-2022")
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (dolist (name +efw-written-files+)
                     (is (equal (%efw-octets outdir "ref.txt") (%efw-octets outdir name))
                         "~A: at LISPSYS 0 must write the default: ~S"
                         name (%efw-octets outdir name)))
                   (is (equal (rest (%efw-octets outdir "ref.txt"))
                              (%efw-octets outdir "l-a.txt"))
                       "at LISPSYS 0 (open P \"a\") must append in the default")
                   (is (= 1 (%count-occurrences "-Efile-write: not forwarded, LISPSYS is" stderr))
                       "one warning for the whole run: ~S" stderr)
                   (is (equal '("R EXACT X EXACT Q OPEN OPEN")
                              (%prefixed-lines "EFW " stdout))
                       "literals and quoted data: ~S" stdout)
                 (is (equal '("5") (%prefixed-lines "OPENSTAR " stdout))
                     "-l w, -l a, --main, -x and REPL each call alfe-open*: ~S" stdout)
                   (is (equal '("5") (%prefixed-lines "OPENSTAR " stdout))
                       "-l w, -l a, --main, -x and REPL each call alfe-open*: ~S" stdout)))
            (delete-workdir outdir))))))

(test protocol-open-write-ccs-reaches-every-action
  "Acceptance, BricsCAD-style runtime (variadic shadows) with
*ALFE-OPEN-WRITE-CCS* \"UTF-16LE\" under a hosted clautolisp: a plain (open P
\"w\") writes UTF-16LE from the -l file, --main, an -x form and a REPL request,
and (open P \"a\") in the -l file appends UTF-16LE; no request is re-printed
(every OPEN is rewritten in the source text). Skipped when clautolisp-sbcl is
not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; -Efile-write on every action test skipped.")
        (let ((outdir (make-test-workdir "efw-ccs-out")))
          (unwind-protect
               (multiple-value-bind (statuses stdout stderr)
                   (%drive-open-actions binary outdir :ccs "UTF-16LE"
                                                     :dialect "bricscad-v25")
                 (is (every (lambda (s) (search " OK" s)) statuses)
                     "every request must succeed: ~S~%~A" statuses stderr)
                 (dolist (name +efw-written-files+)
                   (is (member (%efw-octets outdir name)
                               '((65 0 233 0) (255 254 65 0 233 0)) :test #'equal)
                       "~A: (open P \"w\") must write UTF-16LE: ~S"
                       name (%efw-octets outdir name)))
                 (is (member (%efw-octets outdir "l-a.txt")
                             '((233 0) (255 254 233 0)) :test #'equal)
                     "l-a.txt: (open P \"a\") must append UTF-16LE: ~S"
                     (%efw-octets outdir "l-a.txt"))
                 (is (equal '("R EXACT X EXACT Q OPEN OPEN")
                            (%prefixed-lines "EFW " stdout))
                     "literals and quoted data: ~S" stdout)
                 (is (equal '("5") (%prefixed-lines "OPENSTAR " stdout))
                     "-l w, -l a, --main, -x and REPL each call alfe-open*: ~S" stdout)
                 (is (equal '("0") (%prefixed-lines "PRINTED-L " stdout))
                     "the -l file must be rewritten in its text: ~S" stdout))
            (delete-workdir outdir))))))

(test protocol-open-not-rewritten-without-efile-write
  "Without -Efile-write (neither *ALFE-OPEN-WRITE-CCS* nor *ALFE-OPEN-WRITE-ARG*)
nothing changes, on either runtime: every action writes exactly like the
unrewritten reference, no warning, and nothing is re-printed. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; -Efile-write on every action test skipped.")
        (let ((outdir (make-test-workdir "efw-none-out")))
          (unwind-protect
               (dolist (no-rest '(nil t))
                 (%efw-clear outdir)
                 (multiple-value-bind (statuses stdout stderr)
                     (%drive-open-actions binary outdir :assume-no-rest-p no-rest
                                                        :dialect "autocad-2022")
                   (is (every (lambda (s) (search " OK" s)) statuses)
                       "every request must succeed: ~S~%~A" statuses stderr)
                   (dolist (name +efw-written-files+)
                     (is (equal (%efw-octets outdir "ref.txt") (%efw-octets outdir name))
                         "~:[variadic~;fixed-arity~] ~A: must write the default: ~S"
                         no-rest name (%efw-octets outdir name)))
                   (is (not (search "-Efile-write" stderr)) "no warning: ~S" stderr)
                   (is (equal '("0") (%prefixed-lines "PRINTED-L " stdout))
                       "nothing re-printed: ~S" stdout)
                   (is (equal '("0") (%prefixed-lines "OPENSTAR " stdout))
                       "alfe-open* never called: ~S" stdout)))
            (delete-workdir outdir))))))

(defun %forward-probe-run (binary e1-dir way unicode-p)
  "Run lispsys-forward-probe.lsp the WAY run-lispsys-bom-probe.ps1 does
(:alfe-load, :l or :x) on the hosted engine, AutoCAD-style, with
*ALFE-OPEN-WRITE-ARG* \"utf8\" and alfe-lispsys-unicode-p answering UNICODE-P.
Returns (values statuses stdout stderr)."
  (let ((probe (namestring
                (asdf:system-relative-pathname
                 "autolisp-front-end"
                 "tests/scenarios/entities/lispsys-forward-probe.lsp")))
        (previous-dir (set-environment-variable "E1_DIR" e1-dir))
        (previous-mode (set-environment-variable "E1F_MODE"
                                                 (if (eq way :x) "x" ""))))
    (unwind-protect
         (drive-hosted-engine
          binary
          (append
           (list (if unicode-p
                     "(defun alfe-lispsys-unicode-p () T)"
                     "(defun alfe-lispsys-unicode-p () nil)"))
           (ecase way
             (:alfe-load (list (format nil "(alfe-load ~S)" probe)))
             (:l (list (format nil "(load ~S)" probe)))
             (:x (list (format nil "(load ~S)" probe)
                       "(e1f-x (open (e1f-xp 'w) (e1f-xm 'w)) (open (e1f-xp 'a) (e1f-xm 'a)))"))))
          :open-write-arg "utf8"
          :assume-no-rest-p t
          :dialect "autocad-2022")
      (set-environment-variable "E1_DIR" (or previous-dir ""))
      (set-environment-variable "E1F_MODE" (or previous-mode "")))))

(test protocol-lispsys-forward-probe-three-ways
  "The CAD probe itself, run the three ways run-lispsys-bom-probe.ps1 runs it
(alfe-load entry, plain -l, -x), on the hosted engine as AutoCAD 2022: at
LISPSYS 1/2 every way reports \"w SIZE 4\" and \"a SIZE 2\" with no WARN, at
LISPSYS 0 \"w SIZE 3\", \"a SIZE 1\" and one WARN -- the expectations the CAD
job is read against. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; forward probe test skipped.")
        (let ((e1-dir (make-test-workdir "e1f-dir")))
          (unwind-protect
               (dolist (way '(:alfe-load :l :x))
                 (dolist (unicode-p '(t nil))
                   (multiple-value-bind (statuses stdout stderr)
                       (%forward-probe-run binary
                                           (string-right-trim "/" (namestring e1-dir))
                                           way unicode-p)
                     (let ((lines (%prefixed-lines "ENC E1F " (without-returns stdout))))
                       (is (every (lambda (s) (search " OK" s)) statuses)
                           "~A: every request must succeed: ~S~%~A" way statuses stderr)
                       (is (member (if unicode-p "w SIZE 4" "w SIZE 3") lines :test #'string=)
                           "~A LISPSYS ~:[0~;1/2~]: ~S" way unicode-p lines)
                       (is (member (if unicode-p "a SIZE 2" "a SIZE 1") lines :test #'string=)
                           "~A LISPSYS ~:[0~;1/2~]: ~S" way unicode-p lines)
                       (is (= (if unicode-p 0 1)
                              (%count-occurrences "WARN -Efile-write" stderr))
                           "~A LISPSYS ~:[0~;1/2~]: WARN count: ~S" way unicode-p stderr)))))
            (delete-workdir e1-dir))))))

(test protocol-open-rewrite-text-keeps-the-source
  "alfe-open-rewrite-text, the CAD-side textual OPEN rewrite: an OPEN call is
wrapped as (alfe-open* (list ...)) and everything else of the text is kept
-- real literals, case, spacing, comments; quoted lists (' and QUOTE /
FUNCTION), strings and comments (; and ;| |;) are never rewritten; nested
OPEN calls are all rewritten. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary))
        (cases
          '(("(setq f (open p \"w\"))"
             "(setq f (alfe-open* (list p \"w\")))")
            ("(OPEN)" "(alfe-open* (list))")
            ("(setq r 1.5707963267948966  f ( Open  p \"a\" ) )"
             "(setq r 1.5707963267948966  f ( alfe-open* (list  p \"a\" )) )")
            ("(list '(open a) (quote (open b)) (function (lambda () (open c))) \"(open d\" (open e))"
             "(list '(open a) (quote (open b)) (function (lambda () (open c))) \"(open d\" (alfe-open* (list e)))")
            (#.(format nil "(progn ;| (open x) |; (open y \"w\") ; (open z~% (opened 1))")
             #.(format nil "(progn ;| (open x) |; (alfe-open* (list y \"w\")) ; (open z~% (opened 1))"))
            ("(foo (open (open a \"r\") \"w\"))"
             "(foo (alfe-open* (list (alfe-open* (list a \"r\")) \"w\")))")
            ("(setq s \"\\\"(open\" t (open s \"w\"))"
             "(setq s \"\\\"(open\" t (alfe-open* (list s \"w\")))"))))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; OPEN text rewrite test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary
             (loop for (in expected) in cases
                   for i from 1
                   collect (format nil "(progn (setq txt (alfe-open-rewrite-text ~A)) (princ (strcat \"TXT~D \" (if (= txt ~A) \"SAME\" (vl-prin1-to-string txt)) \"\\n\")))"
                                   (%autolisp-string-literal in) i
                                   (%autolisp-string-literal expected))))
          (is (every (lambda (s) (search " OK" s)) statuses)
              "every request must succeed: ~S~%~A" statuses stderr)
          (loop for (in expected) in cases
                for i from 1
                do (let ((got (first (%prefixed-lines (format nil "TXT~D " i)
                                                      stdout))))
                     (is (equal "SAME" got)
                         "case ~D: ~S expected ~S, got ~A" i in expected got)))))))

;;; --- the AutoCAD normaliser pads the TEXT, not a re-printed form ------
;;;
;;; alfe-normalised-form-reals-autocad. On AutoCAD (no &rest) a 1-argument
;;; princ/print/prin1/load is padded to 2 arguments. That rebuilt form used
;;; to be PRINTED back, and AutoCAD's rtos stops at 16 significant digits
;;; and a 2-digit exponent: pi/2 lost its last digit. The padding is now
;;; made in the source text (alfe-normalize-princ-text), checked by reading
;;; it back (alfe-normalized-source-text), and the printer is only the
;;; fallback.

(test protocol-normalize-princ-text-pads-in-the-source
  "alfe-normalize-princ-text, the CAD-side textual twin of the AutoCAD
output normaliser: a princ/print/prin1 call with 0 to 2 arguments gets its
head replaced by the alfe-owned autolisp-princ-to / -print-to / -prin1-to
and, with 1 argument, \" nil\" before its closing parenthesis; an empty
(princ) or (terpri) becomes (autolisp-princ-newline), an empty print/prin1
gets \\\"\\\" nil, (prompt X) becomes (autolisp-emit-prompt X), a 1-argument
load gets \" nil\", and everything else of the text is kept -- real
literals, case, spacing, comments. Quoted lists (' and QUOTE / FUNCTION),
lists in head position, strings and comments are never rewritten; a call
with more arguments than the primitive takes is left alone; nested calls
are all rewritten (alfe-autocad-fixed-arity-output-shadows). alfe-normalized-source-text returns the
padded text only when it reads back EQUAL to the normalised form, and NIL
(-> the printer) otherwise. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary))
        (cases
          '(("(princ 1.5707963267948966)"
             "(autolisp-princ-to 1.5707963267948966 nil)")
            ("(progn (setq a 123456789012345678.0)  (PRINC) )"
             "(progn (setq a 123456789012345678.0)  (autolisp-princ-newline) )")
            ("(print)" "(autolisp-print-to \"\" nil)")
            ("(prin1 'x)" "(autolisp-prin1-to 'x nil)")
            ("(princ x f)" "(autolisp-princ-to-file x f)")
            ("(PRINT x f)" "(autolisp-print-to-file x f)")
            ("(princ x f g)" "(princ x f g)")
            ("(load \"a.lsp\")" "(load \"a.lsp\" nil)")
            ("(load \"a.lsp\" 1)" "(load \"a.lsp\" 1)")
            ("(princ (princ 1.0e300))"
             "(autolisp-princ-to (autolisp-princ-to 1.0e300 nil) nil)")
            ("(prin1 (print 2) f)" "(autolisp-prin1-to-file (autolisp-print-to 2 nil) f)")
            ("(prompt \"p\")" "(autolisp-emit-prompt \"p\")")
            ("(prompt (princ 1))" "(autolisp-emit-prompt (autolisp-princ-to 1 nil))")
            ("(progn (TERPRI) (terpri f))" "(progn (autolisp-princ-newline) (terpri f))")
            ("(princ \"a;b(princ c)\")" "(autolisp-princ-to \"a;b(princ c)\" nil)")
            ("((princ a) b)" "((princ a) b)")
            ("(list '(princ a) (quote (princ b)) (function (lambda () (princ c))) (princ e))"
             "(list '(princ a) (quote (princ b)) (function (lambda () (princ c))) (autolisp-princ-to e nil))")
            (#.(format nil "(progn ;| (princ x) |; (princ y) ; (princ z~% (princed 1))")
             #.(format nil "(progn ;| (princ x) |; (autolisp-princ-to y nil) ; (princ z~% (princed 1))")))))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; princ text normaliser test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary
             (append
              (loop for (in expected) in cases
                    for i from 1
                    collect (format nil "(progn (setq txt (alfe-normalize-princ-text ~A)) (princ (strcat \"TXT~D \" (if (= txt ~A) \"SAME\" (vl-prin1-to-string txt)) \"\\n\")))"
                                    (%autolisp-string-literal in) i
                                    (%autolisp-string-literal expected)))
              (list
               ;; The verified text, and the fallback (NIL) when the source
               ;; does not match the form, or is missing.
               (concatenate
                'string
                "(progn (setq f (read \"(princ 1.5707963267948966)\"))"
                " (setq n (autolisp-normalize-princ-call-impl f))"
                " (princ (strcat \"CHECK \""
                " (vl-prin1-to-string (alfe-normalized-source-text f n \"(princ 1.5707963267948966)\"))"
                " \" \" (vl-prin1-to-string (alfe-normalized-source-text f n \"(princ 2.5)\"))"
                " \" \" (vl-prin1-to-string (alfe-normalized-source-text f n nil))"
                " \"\\n\")))")))
             :assume-no-rest-p nil)
          (is (every (lambda (s) (search " OK" s)) statuses)
              "every request must succeed: ~S~%~A" statuses stderr)
          (loop for (in expected) in cases
                for i from 1
                do (let ((got (first (%prefixed-lines (format nil "TXT~D " i)
                                                      stdout))))
                     (is (equal "SAME" got)
                         "case ~D: ~S expected ~S, got ~A" i in expected got)))
          (is (equal '("\"(autolisp-princ-to 1.5707963267948966 nil)\" nil nil")
                     (%prefixed-lines "CHECK " stdout))
              "alfe-normalized-source-text: ~S" stdout)))))

(defparameter +autocad-rtos-real-printer-form+
  (concatenate 'string
               "(defun autolisp-real-source-text (x)"
               " (setq *rtn-printed* (1+ *rtn-printed*))"
               " (rtos x 1 15))")
  "AutoLISP that makes the hosted clautolisp print a REAL for source the
way alfe's printer manages on AutoCAD: 16 significant digits (AutoCAD's
rtos cannot give 17), and count the calls in *RTN-PRINTED*.")

(test protocol-normalised-form-reals-reach-the-engine-exactly
  "Acceptance on the AutoCAD (fixed-arity) shadow path: a form the AutoCAD
normaliser pads -- (princ <17-digit real>), and a progn holding a 1-arg
princ next to a setq of pi/2 and of a 17-digit integer-valued real --
reaches the engine with its literals' digits intact, and the real printer
is not called at all. The hosted clautolisp's real printer is replaced by
one that, like AutoCAD's rtos, keeps 16 significant digits: before the
fix the padded form was printed back with it, and every one of these
literals arrived rounded. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; normalised real transport test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary
             (list
              "(setq *rtn-printed* 0)"
              +autocad-rtos-real-printer-form+
              ;; The stub really rounds (otherwise this test proves nothing).
              "(princ (strcat \"STUB \" (autolisp-real-source-text (read \"1.5707963267948966\")) \"\\n\"))"
              "(setq *rtn-printed* 0)"
              ;; Normalised: the inner 1-arg princ is padded on AutoCAD.
              "(setq rtn-p (princ 1.5707963267948966))"
              "(progn (setq rtn-j 123456789012345678.0 rtn-e 1.2345678901234567) (princ \"\"))"
              (concatenate
               'string
               "(princ (strcat"
               " \"\\nRTN P \" (if (= rtn-p (read \"1.5707963267948966\")) \"EXACT\" \"ROUNDED\")"
               " \" J \" (if (= rtn-j (read \"123456789012345678.0\")) \"EXACT\" \"ROUNDED\")"
               " \" E \" (if (= rtn-e (read \"1.2345678901234567\")) \"EXACT\" \"ROUNDED\")"
               " \" PRINTED \" (itoa *rtn-printed*)"
               " \"\\n\"))"))
             :assume-no-rest-p t)
          (is (every (lambda (s) (search " OK" s)) statuses)
              "every request must succeed: ~S ~S" statuses stderr)
          (is (equal '("1.570796326794897E+00") (%prefixed-lines "STUB " stdout))
              "stub: ~S" stdout)
          (is (equal '("P EXACT J EXACT E EXACT PRINTED 0")
                     (%prefixed-lines "RTN " stdout))
              "normalised forms must travel as their (padded) text: ~S" stdout)))))

(test protocol-autocad-source-open-takes-no-third-argument
  "G3 on AutoCAD: the deported loader opens a source with a plain (open P \"r\"),
never (open P \"r\" \"utf8\") -- measured on AutoCAD 2022: the third argument is
an error at LISPSYS 0 and, at LISPSYS 1 / 2, returns the BOM as a character and
stops at a byte that is not UTF-8, where the plain read decodes UTF-8 with a
cp1252 fallback. Checked under a hosted clautolisp whose OPEN is replaced by a
two-argument one: AUTOLISP-SOURCE-OPEN-ENCODED-TRY must not call it with three.
Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; AutoCAD source-open test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((src (merge-pathnames "g3-src.lsp" workdir)))
                 (with-open-file (out src :direction :output
                                          :if-exists :supersede
                                          :if-does-not-exist :create
                                          :external-format :utf-8)
                   (format out "(setq g3 1)~%"))
                 (list "(setq g3--real-open open)"
                       "(defun open (g3--p g3--m) (g3--real-open g3--p g3--m))"
                       (format nil "(progn (setq g3--r (vl-catch-all-apply ~
'autolisp-source-open-encoded-try (list ~S \"UTF-8\" \"AUTOCAD\"))) ~
(if (vl-catch-all-error-p g3--r) (princ \" THREE-ARGS\") ~
(progn (close g3--r) (princ \" TWO-ARGS\"))) (setq open g3--real-open) (princ))"
                               (namestring src))))))
          (is (every (lambda (s) (search " OK" s)) statuses)
              "every request must succeed: ~S~%~A" statuses stderr)
          (is (search "TWO-ARGS" (without-returns stdout))
              "AutoCAD's source open must take two arguments: ~S" stdout)))))

(test protocol-a-loaded-file-may-setq-the-loaders-names
  "alfe-load-user-setq-clobbers-loader-locals. AutoLISP is dynamically scoped
and a loaded file's forms run INSIDE the loader, so a user's top-level
(setq f ...) used to assign the loader's own F -- the source being read --
and the next READ-LINE read the user's output file. The loader's locals now
carry an alfe-- prefix: a file that sets every name the loader used (and
opens a file through F) runs to its last form. Skipped when clautolisp-sbcl
is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; loader-locals test skipped.")
        (let ((outdir (make-test-workdir "loader-locals-out")))
          (unwind-protect
               (multiple-value-bind (statuses stdout stderr)
                   (drive-hosted-engine
                    binary nil
                    :forms-fn
                    (lambda (workdir)
                      (let ((user (merge-pathnames "user-locals.lsp" workdir))
                            (out-file (merge-pathnames "out.txt" outdir)))
                        (with-open-file (out user :direction :output
                                                  :if-exists :supersede
                                                  :if-does-not-exist :create
                                                  :external-format :utf-8)
                          (format out "(setq f (open ~S \"w\"))~%(write-char 65 f)~%(close f)~%"
                                  (namestring out-file))
                          (format out "(setq line 1 result 2 path \"p\" prev 3 form 4 r 5 idx 6 args 7 resolved 8 onfailure 9)~%")
                          (format out "(setq locals-reached-the-end T)~%"))
                        (list (format nil "(alfe-load ~S)" (namestring user))
                              "(princ (if locals-reached-the-end \"END-REACHED\" \"STOPPED\"))"))))
                 (is (every (lambda (s) (search " OK" s)) statuses)
                     "every request must succeed: ~S~%~A" statuses stderr)
                 (is (search "END-REACHED" (without-returns stdout)) "stdout ~S" stdout)
                 (is (equal '(65) (%file-octets (merge-pathnames "out.txt" outdir)))))
            (delete-workdir outdir))))))

;;; --- the alfe-- reserved prefix ---------------------------------------
;;;
;;; alfe-eval-request-locals-capture-user-setq. AutoLISP binds a DEFUN's
;;; parameters and /-locals DYNAMICALLY, and on a CAD backend every user
;;; form -- the -l file, -x, --main, REPL input, alfe-load -- is evaluated
;;; while alfe's own CAD-side functions are on the stack (the server loop,
;;; autolisp-eval-request-source, the deported loader, the printers ...). A
;;; user (setq f ...) used to assign the request evaluator's LOCAL F, and
;;; the value was gone when the request returned. Every variable such a
;;; function binds now carries the reserved prefix alfe--; the static check
;;; below keeps it so, and the hosted test proves the user's globals survive.

(defparameter *alfe-runtime-binding-prefix* "alfe--"
  "The prefix every parameter, /-local, LAMBDA parameter and FOREACH
variable of alfe's CAD-side runtime must carry.")

(defparameter *alfe-runtime-binding-allow-list*
  '(;; alfe-error binds it nil around its own (error MSG), so the
    ;; runtime's raise earns no [vendor-operator] notice on a clautolisp
    ;; engine (clautolisp-error-silent-under-autocad). The NAME is the point:
    ;; it is the variable clautolisp reads. No user code runs while it is
    ;; bound: before the call only (type error) runs, and clautolisp unwinds
    ;; the binding before a *error* handler or a vl-catch-all-apply caller
    ;; gets control. The vendors do not read the variable at all.
    "*AUTOLISP-WARN-OUT-OF-DIALECT*")
  "Names alfe's CAD-side runtime may bind WITHOUT the alfe-- prefix, as
case-insensitive strings. A name belongs here only with a comment saying
why no user code can ever run while it is bound.")

(defun %lsp-tokens (text)
  "AutoLISP TEXT as a list of tokens: :OPEN, :CLOSE, :QUOTE, (:STRING s)
or an atom's text. Comments (; and ;| |;) are dropped."
  (let ((tokens '()) (i 0) (n (length text)))
    (flet ((delimiterp (c)
             (member c '(#\( #\) #\' #\" #\; #\Space #\Tab #\Return #\Newline
                         #\Page))))
      (loop while (< i n)
            do (let ((c (char text i)))
                 (cond
                   ((member c '(#\Space #\Tab #\Return #\Newline #\Page))
                    (incf i))
                   ((and (char= c #\;) (< (1+ i) n) (char= (char text (1+ i)) #\|))
                    (let ((end (search "|;" text :start2 (+ i 2))))
                      (setf i (if end (+ end 2) n))))
                   ((char= c #\;)
                    (let ((end (position #\Newline text :start i)))
                      (setf i (or end n))))
                   ((char= c #\")
                    (let ((j (1+ i)))
                      (loop while (and (< j n) (char/= (char text j) #\"))
                            do (when (char= (char text j) #\\) (incf j))
                               (incf j))
                      (push (list :string (subseq text (1+ i) (min j n))) tokens)
                      (setf i (1+ j))))
                   ((char= c #\() (push :open tokens) (incf i))
                   ((char= c #\)) (push :close tokens) (incf i))
                   ((char= c #\') (push :quote tokens) (incf i))
                   (t
                    (let ((j i))
                      (loop while (and (< j n) (not (delimiterp (char text j))))
                            do (incf j))
                      (push (subseq text i j) tokens)
                      (setf i j)))))))
    (nreverse tokens)))

(defun %lsp-forms (text)
  "The forms of AutoLISP TEXT: a symbol or number is its text (a CL
string), a string literal (:STRING s), 'X is (:QUOTE X), a list a list."
  (let ((tokens (%lsp-tokens text)))
    (labels ((read-one ()
               (let ((token (pop tokens)))
                 (cond
                   ((eq token :open)
                    (loop until (or (null tokens) (eq (first tokens) :close))
                          collect (read-one)
                          finally (pop tokens)))
                   ((eq token :quote) (list :quote (read-one)))
                   (t token)))))
      (loop while tokens
            if (eq (first tokens) :close) do (pop tokens)
            else collect (read-one)))))

(defun %lsp-symbol-p (form)
  (stringp form))

(defun %lsp-head-p (form name)
  (and (consp form) (%lsp-symbol-p (first form)) (string-equal (first form) name)))

(defun %lsp-binding-sites (forms)
  "Every binding site in FORMS, as (DESCRIPTION NAMES SETQ-TARGETS): one
per DEFUN (its name, its parameters and /-locals), LAMBDA and FOREACH.
SETQ-TARGETS, for a DEFUN, are the names its body SETQs that no site of
that DEFUN binds -- globals. Quoted data is not code, except a quoted
DEFUN or LAMBDA list, which is code that is EVALed."
  (let ((sites '()))
    (labels ((lambda-list-names (list)
               (when (listp list)
                 (remove-if (lambda (s)
                              (or (not (%lsp-symbol-p s))
                                  (member s '("/" "&rest" "&optional")
                                          :test #'string-equal)))
                            list)))
             (setq-targets (form)
               ;; SETQ targets anywhere in FORM, skipping quoted data.
               (cond
                 ((not (consp form)) '())
                 ((member (first form) '(:quote :string)) '())
                 ((%lsp-head-p form "setq")
                  (loop for (target value) on (rest form) by #'cddr
                        when (%lsp-symbol-p target) collect target
                        append (setq-targets value)))
                 (t (loop for sub in form append (setq-targets sub)))))
             (bound-names (form)
               ;; Every name bound by a site inside FORM, itself included.
               (cond
                 ((not (consp form)) '())
                 ((%lsp-head-p form "defun")
                  (append (lambda-list-names (third form))
                          (loop for sub in (cdddr form) append (bound-names sub))))
                 ((%lsp-head-p form "lambda")
                  (append (lambda-list-names (second form))
                          (loop for sub in (cddr form) append (bound-names sub))))
                 ((%lsp-head-p form "foreach")
                  (append (when (%lsp-symbol-p (second form))
                            (list (second form)))
                          (loop for sub in (cddr form) append (bound-names sub))))
                 ((eq (first form) :string) '())
                 ((eq (first form) :quote) (bound-names (second form)))
                 (t (loop for sub in form append (bound-names sub)))))
             (walk (form)
               (when (and (consp form) (not (eq (first form) :string)))
                 (cond
                   ((%lsp-head-p form "defun")
                    (let ((bound (bound-names form)))
                      (push (list (format nil "defun ~A" (second form))
                                  (lambda-list-names (third form))
                                  (remove-if
                                   (lambda (target)
                                     (member target bound :test #'string-equal))
                                   (setq-targets (cdddr form))))
                            sites)))
                   ((%lsp-head-p form "lambda")
                    (push (list "lambda" (lambda-list-names (second form)) '())
                          sites))
                   ((%lsp-head-p form "foreach")
                    (push (list "foreach"
                                (when (%lsp-symbol-p (second form))
                                  (list (second form)))
                                '())
                          sites)))
                 (mapc #'walk form))))
      (mapc #'walk forms))
    (nreverse sites)))

(defun %alfe-runtime-texts ()
  "(NAME . TEXT) of every AutoLISP text alfe runs on a CAD: the two
vendored runtime files, and the run-common.lsp the file-protocol emitter
writes (both of its shadow branches are in that one text)."
  (let ((workdir (make-test-workdir "runtime-texts")))
    (unwind-protect
         (append
          (mapcar (lambda (basename)
                    (cons basename
                          (alfe.protocol.file:read-file-as-string
                           (%vendored-runtime-source basename))))
                  '("autolisp-bootstrap.lsp" "autolisp-remote-io.lsp"))
          (multiple-value-bind (session path)
              (emit-run-common-with-real-runtime workdir)
            (declare (ignore session))
            (list (cons "run-common.lsp"
                        (alfe.protocol.file:read-file-as-string path)))))
      (delete-workdir workdir))))

(defun %alfe-prefixed-p (name)
  (let ((prefix *alfe-runtime-binding-prefix*))
    (and (> (length name) (length prefix))
         (string-equal prefix name :end2 (length prefix)))))

(defun %alfe-runtime-user-visible-names ()
  "The names alfe's CAD-side runtime binds, WITHOUT the alfe-- prefix:
the names a user program would have lost before the prefix, as
lowercase strings, sorted and unique."
  (let ((names '()))
    (dolist (entry (%alfe-runtime-texts))
      (dolist (site (%lsp-binding-sites (%lsp-forms (cdr entry))))
        (dolist (name (second site))
          (pushnew (string-downcase
                    (if (%alfe-prefixed-p name)
                        (subseq name (length *alfe-runtime-binding-prefix*))
                        name))
                   names :test #'string=))))
    (sort names #'string<)))

(test runtime-binds-only-alfe-prefixed-names
  "Static guard for alfe-eval-request-locals-capture-user-setq: every
parameter, /-local, LAMBDA parameter and FOREACH variable in alfe's
CAD-side runtime -- autolisp-bootstrap.lsp, autolisp-remote-io.lsp and the
run-common.lsp file-protocol.lisp emits -- starts with alfe--, so no user
SETQ can land in a binding of alfe's while its functions are on the
dynamic stack. Names in *ALFE-RUNTIME-BINDING-ALLOW-LIST* are exempt."
  (let ((offenders '()) (sites 0))
    (dolist (entry (%alfe-runtime-texts))
      (dolist (site (%lsp-binding-sites (%lsp-forms (cdr entry))))
        (incf sites)
        (dolist (name (second site))
          (unless (or (%alfe-prefixed-p name)
                      (member name *alfe-runtime-binding-allow-list*
                              :test #'string-equal))
            (push (format nil "~A: ~A binds ~A" (car entry) (first site) name)
                  offenders)))))
    ;; The scanner must actually see the runtime (a broken reader would
    ;; find no site and pass vacuously).
    (is (> sites 150) "only ~D binding sites found" sites)
    (is (null offenders)
        "unprefixed bindings in alfe's CAD runtime:~%~{  ~A~%~}"
        (reverse offenders))))

(test runtime-defuns-setq-no-unprefixed-global
  "Static guard, the other direction: a function of alfe's CAD-side
runtime may SETQ only its own bindings or a *STARRED* global. An
undeclared (setq f ...) in autolisp-protocol-pulse-heartbeat assigned the
USER's global F (or a caller's local F) on every heartbeat, i.e. between
any two requests."
  (let ((offenders '()))
    (dolist (entry (%alfe-runtime-texts))
      (dolist (site (%lsp-binding-sites (%lsp-forms (cdr entry))))
        (dolist (target (third site))
          (unless (and (plusp (length target)) (char= (char target 0) #\*))
            (push (format nil "~A: ~A sets ~A" (car entry) (first site) target)
                  offenders)))))
    (is (null offenders)
        "alfe's CAD runtime SETQs unstarred globals:~%~{  ~A~%~}"
        (reverse offenders))))

(defun %setq-every-name-form (names value)
  (format nil "(setq ~{~A ~D~^ ~})"
          (loop for name in names append (list name value))))

(defun %drive-user-setq-of-runtime-names (binary names &key assume-no-rest-p dialect)
  "Host the real runtime and, for every action a CAD backend evaluates
user code through, SETQ every one of NAMES, then check in a LATER request
that the GLOBAL holds the value: -l (a (load P) request read by the
deported loader) 42, -x 43, REPL input (wrapped in print, as the REPL
does) 44, --main (a function the -l file defines) 45, alfe-load 46. The -l
file also writes through F before setting it. Returns (values statuses
stdout stderr)."
  (drive-hosted-engine
   binary nil
   :assume-no-rest-p assume-no-rest-p
   :dialect dialect
   :forms-fn
   (lambda (workdir)
     (let ((lfile (merge-pathnames "user-names-l.lsp" workdir))
           (afile (merge-pathnames "user-names-a.lsp" workdir))
           (ofile (merge-pathnames "user-names-out.txt" workdir)))
       (with-open-file (out lfile :direction :output :if-exists :supersede
                                  :if-does-not-exist :create :external-format :utf-8)
         (format out "(setq f (open ~S \"w\"))~%(write-char 65 f)~%(close f)~%"
                 (namestring ofile))
         (format out "~A~%" (%setq-every-name-form names 42))
         (format out "(defun zz--main () ~A)~%" (%setq-every-name-form names 45))
         (format out "(setq zz--l-end T)~%"))
       (with-open-file (out afile :direction :output :if-exists :supersede
                                  :if-does-not-exist :create :external-format :utf-8)
         (format out "~A~%" (%setq-every-name-form names 46)))
       (list
        ;; The checker: the names whose GLOBAL value is not V.
        (format nil "(defun zz--check (zz--v zz--tag / zz--s zz--bad) ~
(foreach zz--s '(~{~A~^ ~}) ~
(if (not (equal (eval zz--s) zz--v)) (setq zz--bad (cons zz--s zz--bad)))) ~
(princ (strcat zz--tag \"=\" (if zz--bad (vl-prin1-to-string (reverse zz--bad)) \"ALL\") \"\\n\")))"
                names)
        (format nil "(load ~S)" (namestring lfile))
        "(zz--check 42 \"L\")"
        (%setq-every-name-form names 43)
        "(zz--check 43 \"X\")"
        (format nil "(print ~A)" (%setq-every-name-form names 44))
        "(zz--check 44 \"REPL\")"
        "(zz--main)"
        "(zz--check 45 \"MAIN\")"
        (format nil "(alfe-load ~S)" (namestring afile))
        "(zz--check 46 \"ALFE-LOAD\")"
        (format nil "(princ (if zz--l-end \"L-END\" \"L-STOPPED\"))"))))))

(test protocol-user-setq-of-every-runtime-name-reaches-the-global
  "alfe-eval-request-locals-capture-user-setq, hosted, on the AutoCAD path
(fixed-arity shadows, --dialect autocad) and the BricsCAD path (variadic
shadows, --dialect bricscad): a user SETQ of ANY name alfe's CAD-side
runtime binds -- F, TEXT, R, PATH, FORM, SOURCE, RESULT, ... -- through
-l, -x, REPL input, --main or alfe-load sets the user's GLOBAL, which a
later request reads back. It used to set a local of the request evaluator
and vanish. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary))
        (names (%alfe-runtime-user-visible-names)))
    ;; The name list is the runtime's own: it must include the names the
    ;; ticket saw captured.
    (dolist (name '("f" "text" "r" "path" "form" "source" "err" "normalized"
                    "result" "keep" "req-id" "rc"))
      (is (member name names :test #'string=) "~A not among ~S" name names))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; user-setq test skipped.")
        (loop for (no-rest dialect) in '((t "autocad") (nil "bricscad"))
              do (multiple-value-bind (statuses stdout stderr)
                     (%drive-user-setq-of-runtime-names
                      binary names :assume-no-rest-p no-rest :dialect dialect)
                   (let ((out (without-returns stdout)))
                     (is (every (lambda (s) (search " OK" s)) statuses)
                         "~A: every request must succeed: ~S~%~A"
                         dialect statuses stderr)
                     (dolist (tag '("L" "X" "REPL" "MAIN" "ALFE-LOAD"))
                       (is (search (format nil "~A=ALL" tag) out)
                           "~A, ~A: user globals lost -- stdout ~S"
                           dialect tag out))
                     (is (search "L-END" out) "~A: stdout ~S" dialect out)))))))

(test protocol-failure-inside-a-loaded-file-fails-that-request
  "Acceptance: a form that fails inside a loaded file makes THAT request
fail, at one level and at two, and no failure is ever attributed to a
later request. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; re-entrancy test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((single (merge-pathnames "single.lsp" workdir))
                     (outer (merge-pathnames "outer.lsp" workdir))
                     (inner (merge-pathnames "inner.lsp" workdir)))
                 (dolist (spec (list (cons single ";; single~%(setq ran 1)(/ 1 0)~%")
                                     (cons inner ";; inner~%(setq ran 2)(/ 1 0)~%")))
                   (with-open-file (out (car spec) :direction :output
                                                   :if-exists :supersede
                                                   :if-does-not-exist :create
                                                   :external-format :utf-8)
                     (format out (cdr spec))))
                 (with-open-file (out outer :direction :output
                                            :if-exists :supersede
                                            :if-does-not-exist :create
                                            :external-format :utf-8)
                   (format out "(load ~S)~%" (namestring inner)))
                 (list (format nil "(load ~S)" (namestring single))
                       "(princ 1)"
                       (format nil "(load ~S)" (namestring outer))
                       "(princ 2)"))))
          (is (= 4 (length statuses)))
          ;; 1. one level of loading.
          (is (search " FAIL" (first statuses))
              "a failure in a loaded file must fail ITS request, got ~S"
              (first statuses))
          ;; 2. the next request is innocent and must stay so.
          (is (search " OK" (second statuses))
              "the failure must not be attributed to the next request, got ~S"
              (second statuses))
          ;; 3. two levels: the nested load must fail too.
          (is (search " FAIL" (third statuses))
              "a failure in a NESTED loaded file must fail its request, got ~S"
              (third statuses))
          (is (search " OK" (fourth statuses))
              "the nested failure must not spill over, got ~S" (fourth statuses))
          ;; Both princ forms ran, in order: the session stays usable.
          (is (string= "12" (without-returns stdout)))
          ;; And the diagnostic is the engine's own, twice over.
          (is (search "Division by zero" stderr)
              "the original error text must be reported: ~S" stderr)))))

(test protocol-runtime-raise-carries-its-message-to-user-handlers
  "alfe-runtime-raise-says-division-by-zero: when alfe's CAD-side runtime
raises (here alfe-load of a missing file), a USER handler -- a
vl-catch-all-apply around the call, or a *error* function -- must see the
runtime's own message, LOAD failed: \"...\", not the \"Division by zero\"
of the arithmetic the runtime used to abort with. Run on the AutoCAD and
the BricsCAD shadow paths, and once more with ERROR unbound, which is the
AutoCAD host's situation (no ERROR function) and takes the portable
fallback. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; runtime-raise test skipped.")
        (loop for (no-rest dialect unbind-error-p)
                in '((t "autocad" nil) (nil "bricscad" nil) (t "autocad" t))
              do (multiple-value-bind (statuses stdout stderr engine-diagnostics)
                     (drive-hosted-engine
                      binary
                      (append
                       (when unbind-error-p
                         ;; AutoLISP is a Lisp-1: this is what a host
                         ;; without an ERROR function looks like.
                         (list "(setq error nil)"))
                       (list
                        "(princ (strcat \"<\" (vl-catch-all-error-message (vl-catch-all-apply (quote alfe-load) (list \"/no/such/file-xyz\"))) \">\"))"
                        "(progn (defun *error* (m) (princ (strcat \"[\" m \"]\"))) (alfe-load \"/no/such/file-xyz\"))"))
                      :assume-no-rest-p no-rest :dialect dialect)
                   (declare (ignore statuses stderr))
                   (let ((out (without-returns stdout))
                         (label (format nil "~A~:[~;, ERROR unbound~]"
                                        dialect unbind-error-p)))
                     ;; The fallback quotes the message inside the host's
                     ;; bad-argument text, so its own quotes come back
                     ;; escaped: look for its words there.
                     ;; BricsCAD's ERROR drops its message, so the BricsCAD
                     ;; path takes the fallback too (error-processing-per-
                     ;; dialect).
                     (is (if (or unbind-error-p (string= dialect "bricscad"))
                             (and (search "LOAD failed: " out)
                                  (search "/no/such/file-xyz" out))
                             (search "LOAD failed: \"/no/such/file-xyz\"" out))
                         "~A: a user handler must see the runtime's message: ~S"
                         label out)
                     (is (not (search "ivision by zero" out))
                         "~A: the arithmetic used to abort must not show: ~S"
                         label out)
                     ;; Both handlers ran, each with the message.
                     (is (and (search "<" out) (search "[" out))
                         "~A: both handlers must run: ~S" label out)
                     ;; ERROR is a BricsCAD operator clautolisp adopts, and
                     ;; warns under autocad (clautolisp-error-silent-under-
                     ;; autocad): the runtime's own raise must not earn the
                     ;; user a [vendor-operator] notice from the engine,
                     ;; whatever its dialect.
                     (is (not (search "[vendor-operator]" engine-diagnostics))
                         "~A: the runtime's raise must not warn: ~S"
                         label engine-diagnostics)
                     (is (not (search "[error-message-lost]" engine-diagnostics))
                         "~A: the runtime's raise must not warn: ~S"
                         label engine-diagnostics)))))))

(test protocol-alfe-error-signals-its-message-on-every-host
  "alfe-error is alfe's portable raise: where ERROR is a function that keeps
its message (clautolisp outside --dialect bricscad) the message a handler
gets is MSG verbatim; where ERROR drops it (BricsCAD, and clautolisp
--dialect bricscad) or is absent (AutoCAD, simulated by unbinding ERROR), it
is quoted inside the host's bad-argument error. alfe defines no ERROR of its own: unbound before, it is
still unbound after. And it warns nothing on the engine. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; alfe-error test skipped.")
        (loop for (no-rest dialect unbind-error-p)
                in '((t "autocad" nil) (nil "bricscad" nil) (t "autocad" t)
                     ;; strict has no ERROR, whatever the user unbinds
                     (t "strict" t))
              do (multiple-value-bind (statuses stdout stderr engine-diagnostics)
                     (drive-hosted-engine
                      binary
                      (append
                       (when unbind-error-p (list "(setq error nil)"))
                       (list
                        "(princ (strcat \"<\" (vl-catch-all-error-message (vl-catch-all-apply (quote alfe-error) (list \"How do you do\"))) \">\"))"
                        "(progn (defun *error* (m) (princ (strcat \"[\" m \"]\"))) (alfe-error \"How do you do\"))"
                        "(princ (strcat \"type=\" (vl-princ-to-string (type error))))"))
                      :assume-no-rest-p no-rest :dialect dialect)
                   (declare (ignore statuses stderr))
                   (let ((out (without-returns stdout))
                         (label (format nil "~A~:[~;, ERROR unbound~]"
                                        dialect unbind-error-p)))
                     (when unbind-error-p
                       (is (search "type=nil" out)
                           "~A: alfe must not define ERROR: ~S" label out))
                     (if (or unbind-error-p (string= dialect "bricscad"))
                         (progn
                           (is (and (search "<" out) (search "How do you do" out))
                               "~A: the message must be quoted: ~S" label out)
                           (is (not (search "<error>" out))
                               "~A: not the bare word error: ~S" label out))
                         (progn
                           (is (search "<How do you do>" out)
                               "~A: the catch must get MSG verbatim: ~S" label out)
                           (is (search "[How do you do]" out)
                               "~A: *error* must get MSG verbatim: ~S" label out)))
                     (is (not (search "[vendor-operator]" engine-diagnostics))
                         "~A: alfe-error must not warn: ~S"
                         label engine-diagnostics)
                     (is (not (search "[error-message-lost]" engine-diagnostics))
                         "~A: alfe-error must not warn: ~S"
                         label engine-diagnostics)))))))

(test protocol-loaded-file-runs-every-form-on-a-line
  "Acceptance: a loaded file whose line carries two forms runs BOTH, in
order. (princ \"x\")(princ \"y\") must print xy, and (setq a 1)(setq b 2)
must leave both bound -- the CAD-side loader used to keep only the first
form of each line and discard the rest without a word. Skipped when
clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; two-forms-per-line test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((f (merge-pathnames "twoforms.lsp" workdir)))
                 (with-open-file (out f :direction :output
                                        :if-exists :supersede
                                        :if-does-not-exist :create
                                        :external-format :utf-8)
                   ;; Two forms on one line, then a form split ACROSS
                   ;; lines after them -- the remainder of a line must be
                   ;; kept when it is the start of a form, not dropped.
                   (write-string "(princ \"x\")(princ \"y\")" out)
                   (terpri out)
                   (write-string "(setq a 1)(setq b 2)" out)
                   (terpri out)
                   (write-string "(princ" out) (terpri out)
                   (write-string "  \"z\")" out) (terpri out))
                 (list (format nil "(load ~S)" (namestring f))
                       "(princ (list (quote a) a (quote b) (if (boundp (quote b)) b (quote UNBOUND))))"))))
          (is (search " OK" (first statuses))
              "the load itself must succeed, got ~S" (first statuses))
          (is (search " OK" (second statuses)))
          ;; xyz: both forms of line 1, and the form spanning lines 3-4.
          (is (string= "xyz(A 1 B 2)" (without-returns stdout))
              "every form must run, in order: ~S" stdout)
          (is (string= "" stderr))))))

;;; --- a ;| block comment |; is a comment ------------------------------
;;;
;;; alfe-cad-source-loader-evaluates-block-comments. The CAD-side
;;; scanners knew only the line comment: `;|' opened a comment that the
;;; newline closed, and the next lines of the block -- SCHMS documents
;;; every function that way -- were read as code. SCHMS job 529707 died
;;; with `no function definition: SYMBOLE', the word after a parenthesis
;;; in the prose `(symbole ou autre valeur)'.

(defun %write-lsp (path text)
  (with-open-file (out path :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create
                            :external-format :utf-8)
    (write-string text out)))

(defparameter +block-comment-file+
  (format nil "~{~A~%~}"
          '(";| @Global"
            "  Nom d'une cle (symbole ou autre valeur) ; \"quote ( paren"
            "  @Returns string: par exemple \":OWN-LIST\""
            "|;"
            "(setq a 1) ;| inline (boom) |; (setq b 2)"
            "(princ \";| not a comment |;\")"
            "(setq c ;| inside (boom) |; 3)"
            ";| several"
            "(boom)"
            "|; (princ \"w\")"
            "(princ \"x\");|tail (boom)|;(princ \"y\")"
            "(setq d 4) ;| opened after a form"
            "(boom)"
            "|;"
            "; a line comment ;| does not open a block"
            "(setq e 5)"))
  "Block comments in every position the acceptance criteria name; any
(boom) that is evaluated fails the load.")

(test protocol-loaded-file-ignores-block-comments
  "Acceptance: the prose of a ;| ... |; block comment is never read or
evaluated -- parentheses, quotes and semicolons included, on one line or
many, before, between, after and inside forms -- while ;| inside a string
stays text and the forms around each comment run exactly once, in order.
Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; block-comment test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((f (merge-pathnames "blockcomments.lsp" workdir)))
                 (%write-lsp f +block-comment-file+)
                 (list (format nil "(load ~S)" (namestring f))
                       "(princ (list a b c d e))"))))
          (is (search " OK" (first statuses))
              "the load must succeed, got ~S -- ~S" (first statuses) stderr)
          (is (search " OK" (second statuses)))
          (is (string= ";| not a comment |;wxy(1 2 3 4 5)"
                       (without-returns stdout))
              "every form must run once, in order, and no comment: ~S" stdout)
          (is (string= "" stderr))))))

(test protocol-block-comment-keeps-source-lines
  "A failure after a multi-line block comment is reported at ITS line,
and an unterminated block comment is an end-of-file error, not code.
Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; block-comment line test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((fails (merge-pathnames "blockfail.lsp" workdir))
                     (unclosed (merge-pathnames "blockopen.lsp" workdir)))
                 (%write-lsp fails (format nil "~{~A~%~}"
                                           '(";| one" "(two)" "three |;"
                                             "(princ \"before\")"
                                             "(no_such_function_after_block)")))
                 (%write-lsp unclosed (format nil "~{~A~%~}"
                                          '("(princ \"ran\")" ";| never closed"
                                            "(boom)")))
                 (list (format nil "(load ~S)" (namestring fails))
                       (format nil "(load ~S)" (namestring unclosed))))))
          (is (search " FAIL" (first statuses)))
          (is (search "line 5" stderr)
              "the failing form is on line 5: ~S" stderr)
          (is (search "NO_SUCH_FUNCTION_AFTER_BLOCK" stderr))
          (is (not (search "BOOM" stderr))
              "no comment text may be evaluated: ~S" stderr)
          (is (search " FAIL" (second statuses)))
          (is (search "block comment" stderr)
              "an unterminated block comment must say so: ~S" stderr)
          (is (string= "beforeran" (without-returns stdout))
              "the forms before each failure ran: ~S" stdout)))))

;;; --- no ; reaches the CAD's READ ---------------------------------------
;;;
;;; alfe-bricscad-v27-read-semicolon-in-string. BricsCAD V27's READ takes a
;;; ; inside a string for a comment once a \" (27.1.05) or a \\ (27.1.07)
;;; came before it. The engine hosted here has no such bug, so the tests
;;; replace its READ by one that fails on ANY text holding a semicolon.

(defparameter +semicolon-hostile-read+
  '("(setq t--native-read read)"
    "(defun read (text) (if (vl-string-search (chr 59) text) (/ 1 0) (t--native-read text)))")
  "Forms that leave the hosted engine with a READ no ; may reach.")

(defparameter +semicolon-strings-file+
  (format nil "~{~A~%~}"
          '("; a leading ; comment"
            "(setq r1 (list \"a;b\"))"
            "(setq r2 (list \"\\\"\" \"a;b\"))"
            "(setq r3 (list \"a\\\"b\" \"a;b\"))"
            "(setq r4 (list \"\\\";\"))"
            "(setq r5 (list \"a;b\" \"\\\"\")) ; after \"a\" form"
            "(setq r6 (list \"\\\\\" ; a \"line\" comment ("
            "               \"a;b\"))"
            "(setq r7 (list \"x\\;y\" ;| block ; comment |; \"a;12\"))"
            "(defun ka (c) (cond ((= c \"\\\"\") \"&quot;\") (t c)))"
            "(setq r8 (ka \"\\\"\"))"))
  "The texts BricsCAD V27 misreads, and their neighbours.")

(test protocol-no-semicolon-reaches-the-cad-read
  "A loaded file and the request forms themselves read right whatever the
CAD's READ makes of a semicolon: in a string, escaped or not, and in line and
block comments. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; semicolon test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine
             binary nil
             :forms-fn
             (lambda (workdir)
               (let ((f (merge-pathnames "semicolons.lsp" workdir)))
                 (%write-lsp f +semicolon-strings-file+)
                 (append +semicolon-hostile-read+
                         (list (format nil "(load ~S)" (namestring f))
                               "(prin1 (list r1 r2 r3 r4 r5 r6 r7 r8))"
                               "(prin1 (list \"\\\"\" \"c;d\" \"\\\\\" \";\")) ; done")))))
          (is (every (lambda (status) (search " OK" status)) statuses)
              "every request must succeed, got ~S -- ~S" statuses stderr)
          (is (string= (concatenate
                        'string
                        "((\"a;b\") (\"\\\"\" \"a;b\") (\"a\\\"b\" \"a;b\") (\"\\\";\")"
                        " (\"a;b\" \"\\\"\") (\"\\\\\" \"a;b\") (\"x;y\" \"a;12\") \"&quot;\")"
                        "(\"\\\"\" \"c;d\" \"\\\\\" \";\")")
                       (without-returns stdout))
              "every string must keep its semicolon: ~S" stdout)
          (is (string= "" stderr))))))

(test protocol-text-for-read-has-no-semicolon
  "The rewriting itself: what READ is given, character for character.
Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; rewriting test skipped.")
        (loop with cases = '(("(a \"b\")"               "(a \"b\")")
                             ("\"a;b\""                 "\"a\\073b\"")
                             ("(\"\\\"\" \"a;b\")"      "(\"\\\"\" \"a\\073b\")")
                             ("(\"\\\\\" \";\")"        "(\"\\\\\" \"\\073\")")
                             ("\"x\\;y\""               "\"x\\073y\"")
                             ("\"x\\\\;y\""             "\"x\\\\\\073y\"")
                             ("(a ; \"b\" (
 c)"                                                    "(a 
 c)")
                             ("(a;| ; \" |;b \"c;d\")"  "(a b \"c\\073d\")")
                             ("(a) ; end"               "(a) ")
                             ("a ;| open"               "a  "))
              with outputs = (multiple-value-bind (statuses stdout)
                                 (drive-hosted-engine
                                  binary
                                  (mapcar (lambda (case)
                                            (format nil "(progn (princ (autolisp-source-text-for-read ~S)) (princ \"@\"))"
                                                    (first case)))
                                          cases))
                               (is (every (lambda (status) (search " OK" status)) statuses))
                               (uiop:split-string stdout :separator "@"))
              for (text expected) in cases
              for output in outputs
              do (is (string= expected (without-returns output))
                     "~S must give ~S, got ~S" text expected output)))))

;;; --- a failure is reported ONCE --------------------------------------
;;;
;;; alfe-cad-error-reported-twice-on-stderr. The server loop wrote each
;;; failure to the session log AND to the wire -- two different files by
;;; design -- but the bridge redirects the session log onto the wire so
;;; CAD-side warnings reach the user at all, and the loop always runs with
;;; that bridge. So every failure arrived twice. pjb saw it in his own
;;; EPURE run and in the SCHME+ AutoCAD jobs, on top of whatever the real
;;; defect was.

(test protocol-a-failure-is-reported-exactly-once
  "One failing request produces ONE `ERROR protocol request N:' line, not
two. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; single-report test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine binary (list "(no_such_function 1)"))
          (declare (ignore stdout))
          (is (search " FAIL" (first statuses)))
          (let ((count 0) (from 0))
            (loop for pos = (search "ERROR protocol request" stderr :start2 from)
                  while pos
                  do (incf count) (setf from (1+ pos)))
            (is (= 1 count)
                "exactly one report expected, got ~D: ~S" count stderr))
          ;; And it still carries the engine's own message.
          (is (search "NO_SUCH_FUNCTION" stderr))))))

;;; --- a failure names a cause ------------------------------------------
;;;
;;; alfe-cad-load-error-message-says-only-error. pjb's BricsCAD run
;;; reported `at line 1, column 1: error' -- correct and useless: it does
;;; not say whether the function was undefined or called wrongly. The
;;; runtime does not lose the text (clautolisp reports "Undefined AutoLISP
;;; function TOUTES_OPTIONS" for the same shapes, from a file and from a
;;; form); BricsCAD's own text for that condition IS the word "error". So
;;; when the engine says nothing useful, the report adds the one piece of
;;; context this side always has: the form.

(test protocol-a-vague-engine-message-gains-the-form
  "A failure whose engine message says nothing -- empty, or the bare word
`error' -- is reported with the FORM appended, and an informative message
is passed through untouched. Skipped when clautolisp-sbcl is not on disk."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; vague-message test skipped.")
        (multiple-value-bind (statuses stdout stderr)
            (drive-hosted-engine binary (list "(error \"\")"
                                              "(error \"error\")"
                                              "(no_such_function 1)"))
          (declare (ignore stdout))
          (is (= 3 (length statuses)))
          (is (every (lambda (s) (search " FAIL" s)) statuses))
          ;; 1. no message at all: say so, and show the form.
          (is (search "the engine supplied no message" stderr))
          (is (search "[form: (ERROR \"\")]" stderr)
              "the form must be shown when there is no message: ~S" stderr)
          ;; 2. the bare word: keep it, note that it is all there was,
          ;;    and show the form.
          (is (search "error -- the engine said no more" stderr))
          (is (search "[form: (ERROR \"error\")]" stderr))
          ;; 3. a real message is passed through, with no form appended.
          (is (search "Undefined AutoLISP function NO_SUCH_FUNCTION" stderr))
          (is (not (search "[form: (NO_SUCH_FUNCTION 1)]" stderr))
              "an informative message must not be padded: ~S" stderr)))))

(test protocol-native-printers-restored-after-loop
  "Native MNL callbacks need the original printer arities after the protocol ends."
  (let ((workdir (make-test-workdir "restore-native-output")))
    (unwind-protect
        (multiple-value-bind (session path)
            (emit-run-common-with-real-runtime workdir)
          (declare (ignore session))
          (let* ((text (alfe.protocol.file:read-file-as-string path))
                 (capture (search "(setq *ALFE-NATIVE-OUTPUT*" text))
                 (bootstrap (search "loading bootstrap:" text))
                 (finished (search "server-loop returned normally" text))
                 (restore (search "(setq princ (car *ALFE-NATIVE-OUTPUT*)" text)))
            (is (and capture bootstrap (< capture bootstrap)))
            (is (and finished restore (< finished restore)))))
      (delete-workdir workdir))))

;;; --- an unattended quit never SAVES -----------------------------------
;;;
;;; The CAD-side runtime ended an unattended session (and a failed
;;; bootstrap) with (command "_QUIT" "_Y"): QUIT's "Save changes?" answered
;;; YES, so a drawing the run had modified was saved -- under the name the
;;; run had last given it, or through the Save As dialog for an unnamed one.
;;; AutoCAD was left on that prompt with the dxf-angles probe's renamed
;;; dxf-angles-probe.dxf (2026-10-23). Every QUIT the runtime issues now
;;; answers NO, and only when DBMOD says there is something to save.

(test protocol-emitted-runtime-quits-without-saving
  "No QUIT in the emitted CAD-side runtime (run-common.lsp, the bootstrap,
the protocol runtime) answers Yes; every QUIT the bootstrap issues is
guarded by DBMOD."
  (let ((workdir (make-test-workdir "quit-no-save")))
    (unwind-protect
        (multiple-value-bind (session path)
            (emit-run-common-with-real-runtime workdir)
          (dolist (file (list path
                              (alfe.protocol.file:protocol-session-bootstrap-lsp-staged
                               session)
                              (alfe.protocol.file:protocol-session-runtime-lsp-staged
                               session)))
            (let ((text (alfe.protocol.file:read-file-as-string file)))
              (dolist (bad '("\"_QUIT\" \"_Y\"" "\"_.QUIT\" \"_Y\"" "QUIT _Y"))
                (is (null (search bad text))
                    "~A answers QUIT with Yes (~A)" (file-namestring file) bad))))
          (let ((boot (alfe.protocol.file:read-file-as-string
                       (alfe.protocol.file:protocol-session-bootstrap-lsp-staged session))))
            (is (search "(defun autolisp-host-quit ()" boot))
            (is (search "(getvar \"DBMOD\")" boot))
            (is (search "(command \"_.QUIT\" \"_N\")" boot))))
      (delete-workdir workdir))))

;;; --- alfe-detached-mode: DETACH, ALFE-SERVE, ALFE-RESUME, hosted ----------

(defparameter *detached-test-driver-lsp*
  "(defun drv-loop (/ f line go)
  (setq go T)
  (while go
    (setq f (open drv-trigger \"r\"))
    (if f
      (progn
        (setq line (read-line f))
        (close f)
        (cond
          ((= line \"SERVE\") (c:alfe-serve))
          ((= line \"RESUME\") (c:alfe-resume) (setq go nil))
          ((= line \"PRINC\") (tf))
          ((= line \"EXIT\") (setq go nil)))
        (vl-file-delete drv-trigger))
      (autolisp-protocol-yield))))
(drv-loop)
"
  "A stand-in for the GUI driver: once the session is detached it waits for
WORKDIR/trigger.txt and runs the command it names, as a driver launching
ALFE-SERVE / ALFE-RESUME (or the application's own code) when the CAD is
idle would. The trigger is deleted once the command returned.")

(defun %detached-trigger (workdir word &key (timeout 30))
  "Ask the stand-in driver to run WORD and wait until it has."
  (let ((path (merge-pathnames "trigger.txt" workdir)))
    (alfe.protocol.file:write-atomic-file path word)
    (loop repeat (* 20 timeout)
          while (clautolisp.pathname-mapping:present-file path)
          do (sleep 0.05))
    (not (clautolisp.pathname-mapping:present-file path))))

(defun %run-detached-hosted-scenario (assume-no-rest-p)
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; hosted detached test skipped.")
        (let ((workdir (make-test-workdir "hosted-detached"))
              (engine nil))
          (unwind-protect
               (multiple-value-bind (session path)
                   (emit-run-common-with-real-runtime
                    workdir :assume-no-rest-p assume-no-rest-p)
                 (let ((driver (merge-pathnames "driver.lsp" workdir))
                       (console (merge-pathnames "engine-console.txt" workdir))
                       (stdout-path (alfe.protocol.file:protocol-session-stdout-path
                                     session)))
                   (alfe.protocol.file:write-atomic-file
                    driver *detached-test-driver-lsp*)
                   (set-environment-variable "TRUSTEDPATHS"
                                             (trustedpaths-spec workdir))
                   (setf engine (uiop:launch-program
                                 (hosted-engine-command binary "-norc" "-q"
                                       "-l" (namestring path)
                                       "-x" (format nil "(setq drv-trigger ~S)"
                                                    (namestring
                                                     (merge-pathnames "trigger.txt"
                                                                      workdir)))
                                       "-l" (namestring driver))
                                 :output (namestring console)
                                 :if-output-exists :supersede
                                 :error-output nil))
                   (is (alfe.protocol.file:wait-for-status-prefix
                        session "READY" :timeout 60))
                   ;; A start-up action defines a function that prints.
                   (alfe.protocol.file:send-stdin
                    session "(defun tf () (princ \"native-zz\") (terpri) (princ))")
                   (is (alfe.protocol.file:wait-for-status-prefix
                        session "DONE 1" :timeout 30))
                   ;; DETACH: the loop ends, DETACHED 1.
                   (alfe.protocol.file:send-control session :detach)
                   (is (alfe.protocol.file:wait-for-status
                        session "DETACHED 1" :timeout 30))
                   ;; Called while detached, that function writes to the
                   ;; CAD's console, not to the protocol.
                   (is (%detached-trigger workdir "PRINC"))
                   ;; ALFE-SERVE evaluates what waits in stdin.txt, numbered
                   ;; on from 1, and detaches again.
                   (alfe.protocol.file:send-stdin session "(princ (+ 40 2))")
                   (is (%detached-trigger workdir "SERVE"))
                   (is (string= "DETACHED 2"
                                (alfe.protocol.file:read-current-status session)))
                   (is (search "42" (alfe.protocol.file:read-file-as-string
                                     stdout-path)))
                   ;; Served cleanly, and recorded for `alfe --result 2'.
                   (is (not (search "ERROR" (alfe.protocol.file:read-file-as-string
                                             (alfe.protocol.file:protocol-session-stderr-path
                                              session))))
                       "the served request left an error")
                   (let ((results (merge-pathnames "protocol/results.txt" workdir)))
                     (is (probe-file results))
                     (when (probe-file results)
                       (is (uiop:string-prefix-p
                            "2 OK " (alfe.protocol.file:read-file-as-string results)))))
                   ;; ALFE-SERVE with nothing waiting returns at once.
                   (is (%detached-trigger workdir "SERVE"))
                   (is (string= "DETACHED 2"
                                (alfe.protocol.file:read-current-status session)))
                   ;; ALFE-RESUME: READY 2, then alfe drives it as before.
                   (alfe.protocol.file:write-atomic-file
                    (merge-pathnames "trigger.txt" workdir) "RESUME")
                   (is (alfe.protocol.file:wait-for-status
                        session "READY 2" :timeout 30))
                   (alfe.protocol.file:send-stdin session "(princ (* 6 7 10))")
                   (multiple-value-bind (ok elapsed last)
                       (alfe.protocol.file:wait-for-status-prefix
                        session "DONE 3" :timeout 30)
                     (declare (ignore elapsed))
                     (is (not (null ok)))
                     (is (search "OK" last)))
                   (is (alfe.protocol.file::prepare-cad-shutdown session :timeout 30))
                   (let ((wire (alfe.protocol.file:read-file-as-string stdout-path)))
                     (is (search "420" wire))
                     (is (not (search "native-zz" wire))
                         "a function called while detached wrote to the protocol: ~S"
                         wire))
                   (ignore-errors (uiop:wait-process engine))
                   (setf engine nil)
                   (is (search "native-zz"
                               (alfe.protocol.file:read-file-as-string console)))))
            (when engine
              (ignore-errors (uiop:terminate-process engine :urgent t))
              (ignore-errors (uiop:wait-process engine)))
            (delete-workdir workdir))))))

(test protocol-detach-serve-resume-hosted
  "alfe-detached-mode, with a real AutoLISP engine (BricsCAD's shadow path):
DETACH ends the loop on DETACHED N with the CAD's own output back;
ALFE-SERVE evaluates the waiting requests and detaches again; with nothing
waiting it returns at once; ALFE-RESUME re-enters for good (READY N) and the
usual close contract ends it."
  (%run-detached-hosted-scenario nil))

(test protocol-detach-serve-resume-hosted-no-rest
  "As protocol-detach-serve-resume-hosted, on AutoCAD's shadow path (no
&rest): the normaliser rewrote the output calls of the function defined
before detaching, and they still reach the CAD's console while detached."
  (%run-detached-hosted-scenario t))

(test protocol-detached-session-reaches-every-document
  "alfe-detached-mode, section 7, with real AutoLISP engines: once the session
detached, protocol/alfe-every-document.lsp loads run-common.lsp as a secondary
load into a document without the runtime (here a second engine, sharing only
the workdir, as two documents share only the files); there ALFE-SERVE serves a
request numbered on from the shared status, and the first document's
ALFE-RESUME then goes on from that number."
  (let ((binary (clautolisp-engine-binary)))
    (if (not binary)
        (is (null (clautolisp-engine-binary))
            "clautolisp-sbcl not present; hosted every-document test skipped.")
        (let ((workdir (make-test-workdir "hosted-every-document"))
              (engine1 nil)
              (engine2 nil))
          (unwind-protect
               (multiple-value-bind (session path)
                   (emit-run-common-with-real-runtime workdir)
                 (let ((driver (merge-pathnames "driver.lsp" workdir))
                       (stub (merge-pathnames "protocol/alfe-every-document.lsp" workdir))
                       (console2 (merge-pathnames "engine2-console.txt" workdir))
                       (trigger2 (merge-pathnames "trigger2.txt" workdir)))
                   (alfe.protocol.file:write-atomic-file driver *detached-test-driver-lsp*)
                   (set-environment-variable "TRUSTEDPATHS" (trustedpaths-spec workdir))
                   (setf engine1 (uiop:launch-program
                                  (hosted-engine-command binary "-norc" "-q"
                                        "-l" (namestring path)
                                        "-x" (format nil "(setq drv-trigger ~S)"
                                                     (namestring (merge-pathnames "trigger.txt" workdir)))
                                        "-l" (namestring driver))
                                  :output nil :error-output nil))
                   (is (alfe.protocol.file:wait-for-status-prefix session "READY" :timeout 60))
                   (alfe.protocol.file:send-stdin session "(setq x 10)")
                   (is (alfe.protocol.file:wait-for-status-prefix session "DONE 1" :timeout 30))
                   (alfe.protocol.file:send-control session :detach)
                   (is (alfe.protocol.file:wait-for-status session "DETACHED 1" :timeout 30))
                   ;; The every-document loader, written once detached.
                   (loop repeat 50 until (probe-file stub) do (sleep 0.1))
                   (is (probe-file stub))
                   (when (probe-file stub)
                     (is (search "(setq *ALFE-SECONDARY-LOAD* T)"
                                 (alfe.protocol.file:read-file-as-string stub))))
                   ;; "Another document": only the loader, then the driver.
                   (setf engine2 (uiop:launch-program
                                  (hosted-engine-command binary "-norc" "-q"
                                        "-l" (namestring stub)
                                        "-x" (format nil "(setq drv-trigger ~S)"
                                                     (namestring trigger2))
                                        "-l" (namestring driver))
                                  :output (namestring console2)
                                  :if-output-exists :supersede
                                  :error-output nil))
                   (sleep 3)
                   (alfe.protocol.file:send-stdin session "(princ (list \"doc2\" (boundp 'x)))")
                   (alfe.protocol.file:write-atomic-file trigger2 "SERVE")
                   (is (alfe.protocol.file:wait-for-status session "DETACHED 2" :timeout 60))
                   (let ((wire (alfe.protocol.file:read-file-as-string
                                (alfe.protocol.file:protocol-session-stdout-path session))))
                     ;; Evaluated in the second document: X is the first one's.
                     (is (search "(doc2 nil)" wire) "stdout: ~S" wire))
                   (is (search "2 OK " (alfe.protocol.file:read-file-as-string
                                        (merge-pathnames "protocol/results.txt" workdir))))
                   (alfe.protocol.file:write-atomic-file trigger2 "EXIT")
                   ;; The first document resumes, numbering on from 2.
                   (alfe.protocol.file:write-atomic-file
                    (merge-pathnames "trigger.txt" workdir) "RESUME")
                   (is (alfe.protocol.file:wait-for-status session "READY 2" :timeout 30))
                   (alfe.protocol.file:send-stdin session "(princ (* 6 7 x))")
                   (is (alfe.protocol.file:wait-for-status-prefix session "DONE 3" :timeout 30))
                   (is (alfe.protocol.file::prepare-cad-shutdown session :timeout 30))
                   (is (search "420" (alfe.protocol.file:read-file-as-string
                                      (alfe.protocol.file:protocol-session-stdout-path session))))))
            (dolist (engine (list engine1 engine2))
              (when engine
                (ignore-errors (uiop:terminate-process engine :urgent t))
                (ignore-errors (uiop:wait-process engine))))
            (delete-workdir workdir))))))
