(in-package #:cl-user)

(require :asdf)

(defparameter *alv-tool-directory* (uiop:pathname-directory-pathname *load-truename*))
(defparameter *alv-root* (truename (merge-pathnames "../../" *alv-tool-directory*)))
(defparameter *reader-root* (truename (merge-pathnames "../clautolisp/" *alv-root*)))

(load (merge-pathnames "autolisp-reader/tools/read-autolisp/generate.lisp" *reader-root*))

#+(and ccl darwin x86-64)
(defun alv-translated-p ()
  (ccl:with-cstrs ((key "sysctl.proc_translated"))
    (ccl:%stack-block ((flag 4) (size 8))
      (setf (ccl:%get-unsigned-long size 0) 4
            (ccl:%get-unsigned-long size 4) 0)
      (and (zerop (ccl:external-call "sysctlbyname"
                                     :address key :address flag :address size
                                     :address (ccl:%null-ptr) :unsigned-doubleword 0
                                     :signed-fullword))
           (= 1 (ccl:%get-unsigned-long flag 0))))))

(defun alv-toplevel (program &rest arguments)
  (declare (ignore program))
  (let ((status (uiop:symbol-call :clautolisp.alv :main arguments)))
    (finish-output *standard-output*)
    (finish-output *error-output*)
    ;; Under Rosetta, CCL's process interrupt during QUIT can abort
    ;; after a completed report (ThreadContextRegisterState.cpp).
    ;; MAIN has unwound its file scopes and both output streams are flushed.
    #+(and ccl darwin x86-64)
    (when (alv-translated-p)
      (ccl:external-call "_exit" :signed-fullword status :void))
    (uiop:quit status)))

(generate-program
 :program-name #+sbcl "alva-sbcl" #+ccl "alva-ccl"
 :main-function "CL-USER::ALV-TOPLEVEL"
 :system-name "autolisp-validation"
 :asdf-directories (list *alv-root* *reader-root*)
 :asd-file (merge-pathnames "autolisp-validation.asd" *alv-root*)
 :release-directory (merge-pathnames "bin/" *alv-tool-directory*))
