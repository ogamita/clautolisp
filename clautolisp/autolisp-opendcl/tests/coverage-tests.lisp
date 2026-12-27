;;;; autolisp-opendcl/tests/coverage-tests.lisp
;;;;
;;;; documentation/opendcl-functions.sexp says which functions of OpenDCL there are.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun coverage-lists ()
  (with-open-file (in (asdf:system-relative-pathname
                       "clautolisp" "autolisp-opendcl/documentation/opendcl-functions.sexp")
                      :external-format :utf-8)
    (loop for entry = (read in nil nil)
          while entry collect entry)))

(defun coverage-names (lists &rest keywords)
  "The names in the lists that begin with one of KEYWORDS."
  (loop for (keyword . names) in lists
        when (member keyword keywords)
          append (remove-if-not #'stringp names)))

(test the-functions-of-opendcl-as-listed
  (let* ((lists (coverage-lists))
         (defined (coverage-names lists :implemented :returns-nil))
         (not-defined (coverage-names lists :not-defined))
         (properties (coverage-names lists :properties)))
    (is (< 500 (length defined)))
    (with-opendcl (:none)
      (flet ((definedp (name)
               (evaluate (format nil "(if ~A T)" name)))
             (old-name (name)
               (format nil "dcl_~A" (substitute #\_ #\- name)))
             (new-name (name)
               (format nil "dcl-~A" name)))
        (is (equal '() (remove-if (lambda (name)
                                    (and (definedp (new-name name))
                                         (definedp (old-name name))))
                                  defined)))
        (is (equal '() (remove-if-not (lambda (name)
                                        (or (definedp (new-name name))
                                            (definedp (old-name name))))
                                      not-defined)))
        (is (equal '() (remove-if (lambda (name)
                                    (and (definedp (format nil "dcl-Control-Get~A" name))
                                         (definedp (format nil "dcl-Control-Set~A" name))))
                                  properties)))))
    ;; none is defined without being listed
    (is (equal '()
               (set-difference
                (append (mapcar #'car clautolisp.autolisp-opendcl::*opendcl-functions*)
                        (mapcar #'car clautolisp.autolisp-opendcl::*opendcl-function-aliases*))
                defined :test #'string-equal)))))
