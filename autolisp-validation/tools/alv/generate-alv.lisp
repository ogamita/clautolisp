(in-package #:cl-user)

(require :asdf)

(defparameter *alv-tool-directory* (uiop:pathname-directory-pathname *load-truename*))
(defparameter *alv-root* (truename (merge-pathnames "../../" *alv-tool-directory*)))
(defparameter *reader-root* (truename (merge-pathnames "../clautolisp/" *alv-root*)))

(load (merge-pathnames "autolisp-reader/tools/read-autolisp/generate.lisp" *reader-root*))

(defun alv-toplevel (program &rest arguments)
  (declare (ignore program))
  (let ((status (uiop:symbol-call :clautolisp.alv :main arguments)))
    (finish-output *standard-output*)
    (finish-output *error-output*)
    (uiop:quit status)))

(generate-program
 :program-name #+sbcl "alv-sbcl" #+ccl "alv-ccl"
 :main-function "CL-USER::ALV-TOPLEVEL"
 :system-name "autolisp-validation"
 :asdf-directories (list *alv-root* *reader-root*)
 :asd-file (merge-pathnames "autolisp-validation.asd" *alv-root*)
 :release-directory (merge-pathnames "bin/" *alv-tool-directory*))
