(require "asdf")
(let ((setup (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname))))
  (when (and (not (find-package :ql)) (probe-file setup))
    (load setup)))
(let ((root (uiop:pathname-parent-directory-pathname
             (uiop:pathname-directory-pathname *load-truename*))))
  (asdf:load-asd (merge-pathnames "../clautolisp/clautolisp.asd" root))
  (asdf:load-asd (merge-pathnames "autolisp-validation.asd" root)))
(uiop:quit
 (handler-case (progn (asdf:test-system "autolisp-validation") 0)
   (error (condition) (format *error-output* "~&~A~%" condition) 1)))
