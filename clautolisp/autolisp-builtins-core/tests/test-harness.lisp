(in-package #:clautolisp.autolisp-builtins-core.tests)

(def-suite autolisp-builtins-core-suite)
(in-suite autolisp-builtins-core-suite)

(defvar *strict-warns* nil
  "When true the strict dialect of a test warns instead of signalling, as
under --strict --portability-warning-mode warn: for the tests about what the
strict dialect answers and prints.")

(defmacro with-strict-warnings (&body body)
  `(let ((*strict-warns* t)) ,@body))

(defun %test-dialect (name)
  "The dialect called NAME, a keyword or a string; see *STRICT-WARNS*."
  (if (and *strict-warns* (string-equal "strict" (string name)))
      (clautolisp.autolisp-reader:make-autolisp-dialect
       :name :strict :portability-warning-mode :warn)
      (clautolisp.autolisp-reader:find-autolisp-dialect name)))

(defun %test-session-mode (context)
  "Give CONTEXT's session the mode of *STRICT-WARNS*: for the sources that
choose their dialect with *AUTOLISP-DIALECT*."
  (when *strict-warns*
    (clautolisp.autolisp-runtime:set-portability-warning-mode context :warn)))
