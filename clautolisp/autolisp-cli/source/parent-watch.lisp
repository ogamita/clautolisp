(in-package #:clautolisp.autolisp-cli)

;;;; --exit-with-parent PID: end the program when its parent process is gone.
;;;;
;;;; A program that launches clautolisp as an engine normally ends it. Killed
;;;; (SIGKILL, or a SIGTERM that interrupts its clean-up), it cannot, and an
;;;; engine that waits for requests then waits for ever, using a processor
;;;; (hosted-engine-orphans-after-killed-parent.issue). Only the engine can
;;;; notice, so it watches its parent.
;;;;
;;;; On POSIX a process whose parent ends is given another parent, so the watch
;;;; compares getppid() with PID. This is not fooled by a later process that
;;;; reuses the number PID, as asking whether PID exists would be. PID comes
;;;; from the launcher rather than from getppid() at start-up, so a parent that
;;;; ended before the watch began is noticed too.
;;;;
;;;; The watch is a thread: it also ends a program whose evaluation never
;;;; returns. MS-Windows has no getppid() and gives an orphan no other parent:
;;;; there the option is accepted and does nothing.

(defparameter *parent-watch-interval* 1
  "Seconds between two looks at the parent process.")

(defparameter *parent-gone-exit-status* 129
  "The exit status when the parent is gone: 128 + SIGHUP, what a program whose
session ended would give. Usually nobody is left to read it.")

(defun current-parent-process-id ()
  "The id of the parent of this process, or NIL on MS-Windows."
  (unless (uiop:os-windows-p)
    (cffi:foreign-funcall "getppid" :int)))

(defun %exit-for-lost-parent ()
  "End the process at once. Nothing is flushed, unlike ABRUPT-EXIT: another
thread may be using the streams, and what they lead to went with the parent."
  #+sbcl (sb-ext:exit :code *parent-gone-exit-status* :abort t)
  #-sbcl (cffi:foreign-funcall "_exit" :int *parent-gone-exit-status* :void))

(defun start-parent-watch (pid &key (exit #'%exit-for-lost-parent))
  "Start a thread that calls EXIT once the parent of this process is not PID.
Returns the thread, or NIL where the parent cannot be known (MS-Windows)."
  (when (current-parent-process-id)
    (bordeaux-threads:make-thread
     (lambda ()
       (loop while (eql pid (current-parent-process-id))
             do (sleep *parent-watch-interval*))
       (funcall exit))
     :name "parent-watch")))
