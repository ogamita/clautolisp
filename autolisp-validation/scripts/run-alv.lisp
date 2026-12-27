(require "asdf")
(let ((setup (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname))))
  (when (and (not (find-package :ql)) (probe-file setup))
    (load setup)))
(let* ((root (uiop:pathname-parent-directory-pathname
              (uiop:pathname-directory-pathname *load-truename*))))
  ;; Resolve sibling project by pathname, never by loading analyzed input.
  (asdf:load-asd (merge-pathnames "../clautolisp/clautolisp.asd" root))
  (asdf:load-asd (merge-pathnames "autolisp-validation.asd" root)))
(asdf:load-system "autolisp-validation")
(uiop:quit (uiop:symbol-call :clautolisp.alv :main))
