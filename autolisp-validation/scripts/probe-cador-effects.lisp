(require "asdf")
(let ((setup (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname))))
  (when (and (not (find-package :ql)) (probe-file setup))
    (load setup)))
(let ((root (uiop:pathname-parent-directory-pathname
             (uiop:pathname-directory-pathname *load-truename*))))
  (asdf:load-asd (merge-pathnames "../clautolisp/clautolisp.asd" root))
  (asdf:load-asd (merge-pathnames "autolisp-validation.asd" root)))
(asdf:load-system "clautolisp/cador")
(in-package #:clautolisp.cador)
;; Intersect the specification snapshot with actual dispatch, including
;; writable system variable commands and aliases. Do not execute user input.
(let ((host (make-cador)))
  (with-open-file (input "rules/spec-command-contracts-0.14.87.tsv" :external-format :utf-8)
    (read-line input)
    (with-open-file (out (uiop:getenv "ALV_EFFECTS") :direction :output
                         :if-exists :supersede :external-format :utf-8)
      (loop for line = (read-line input nil) while line
            for fields = (uiop:split-string line :separator '(#\Tab))
            for name = (third fields) for status = (ninth fields)
            for handler = (%command-handler host name)
            do (assert (= 15 (length fields)))
               (when (and (gethash name *inventoried-commands*)
                          (equal name (%resolve-command-name host name))
                          (or (and (not handler) (equal status "not-implemented"))
                              (and (eq handler '%cmd-recognised-noop)
                                   (equal status "model-no-op"))))
                 (format out "~A ~A~%" status name))))))
