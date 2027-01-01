;;; build-cadgui-lib.lisp -- compile clautolisp/cadgui and its whole dependency
;;; closure into ONE monolithic static library (clautolisp-cadgui.a) that the
;;; C++ cadgui shell links in, so the shell initializes the engine from C
;;; (ecl_init_module) instead of asdf:load-system at runtime. No ASDF planner
;;; at runtime => no warm-cache PLAN::STAMP overflow, and no ~96 s recompile.
;;;
;;; Unlike image-op/program-op (which link libcmp.a -- absent from this Debian
;;; ECL), a monolithic static library is just `ar` over the compiled objects,
;;; so it builds here. The shell links libecl.so dynamically (ecl-config).
;;;
;;; Build COLD (build-cadgui-lib.sh clears the cache first) so make-build's own
;;; ASDF planning does not hit the warm-cache overflow.
(setf *debugger-hook*
      (lambda (c h) (declare (ignore h))
        (format *error-output* "~&build-cadgui-lib: build failed: ~A~%" c)
        (finish-output *error-output*)
        (ext:quit 1)))
(ext:set-limit 'ext:binding-stack (* 1024 1024 64))
(ext:set-limit 'ext:frame-stack  (* 1024 1024))
(ext:set-limit 'ext:lisp-stack   (* 1024 1024 64))

(require :asdf)                          ; cold build: the ASDF upgrade is harmless
(let ((ql (merge-pathnames #p"quicklisp/setup.lisp" (user-homedir-pathname))))
  (when (probe-file ql) (load ql)))
(when (find-package :ql)
  (funcall (read-from-string "ql:quickload")
           (list "babel" "trivial-gray-streams" "cffi") :silent t))

(let* ((root (uiop:ensure-directory-pathname
              (or (ext:getenv "CADGUI_CLAUTOLISP_DIR") ".")))
       (out  (merge-pathnames "cadgui/shell/" root)))
  (asdf:load-asd (merge-pathnames "clautolisp.asd" root))
  ;; Load the whole system INTO THE IMAGE before make-build. ECL's monolithic
  ;; bundle initialisation forward-references BT2::%MAKE-LOCK (bordeaux-threads-2's
  ;; ECL lock constructor, apiv2/impl-ecl.lisp) when the system is not already
  ;; loaded, aborting the build with "The function BT2::%MAKE-LOCK is undefined"
  ;; on some ECL builds -- reproduced on macOS / ECL 24.5.10, where make-build of
  ;; a monolithic bundle whose closure includes bordeaux-threads fails. Debian's
  ;; ECL happened to order the bundle init safely, so Linux never hit it. Loading
  ;; the system first (so every function is defined in the running image before
  ;; the bundle is emitted) fixes it on both. Verified against bordeaux-threads
  ;; alone on thalassa: make-build fails cold, succeeds after load-system.
  (format t "~&build-cadgui-lib: loading clautolisp/cadgui into the image ...~%")
  (asdf:load-system "clautolisp/cadgui")
  (format t "~&build-cadgui-lib: building the monolithic static library ...~%")
  ;; NB: ECL's monolithic bundle assigns a RANDOMISED init symbol
  ;; (init_lib__<tag>); :init-name is not honoured here. build-cadgui-lib.sh
  ;; extracts the real symbol from the archive with nm afterwards.
  (let ((lib (asdf:make-build "clautolisp/cadgui"
                              :type :static-library
                              :monolithic t
                              :move-here out)))
    ;; Belt-and-suspenders: if make-build somehow returns without producing the
    ;; archive (e.g. a bundle init error ECL only prints at C level and does not
    ;; signal to the debugger-hook), fail loudly with a non-zero exit rather than
    ;; letting the caller see success -- the bug this file documents.
    (let ((path (if (consp lib) (first lib) lib)))
      ;; make-build may hand back a file under a name or extension this platform
      ;; did not expect (the Windows/MinGW ECL names and/or places the monolithic
      ;; static library differently from Debian's and macOS's). If the returned
      ;; path does not resolve, recover by scanning OUT for any *all-systems.*
      ;; the build left there, and -- either way on failure -- dump what make-build
      ;; returned and what the directory holds, so a CI log pins the cause.
      (unless (and path (probe-file path))
        (let ((found (or (directory (merge-pathnames "*all-systems.*" out))
                         (directory (merge-pathnames "*.a" out))
                         (directory (merge-pathnames "*.lib" out)))))
          (if found
              (setf path (first found))
              (progn
                (format *error-output* "~&build-cadgui-lib: make-build produced no library~%")
                (format *error-output* "  make-build returned: ~S~%" lib)
                (format *error-output* "  move-here dir      : ~A~%" out)
                (format *error-output* "  files there        : ~{~%    ~A~}~%"
                        (directory (merge-pathnames "*.*" out)))
                (finish-output)
                (ext:quit 2))))))
    (format t "~&build-cadgui-lib: wrote ~A~%" lib)))
(finish-output)
(ext:quit 0)
