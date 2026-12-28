(in-package #:clautolisp.alv)

;; Embed the generated Cador catalogue in the standalone image.
(defparameter *cad-command-names*
  (with-open-file (in (asdf:system-relative-pathname "clautolisp" "cador/data/cad-commands.sexp")
                      :external-format :utf-8)
    (with-standard-io-syntax
      (let ((*read-eval* nil) (names (make-hash-table :test 'equal)))
        (dolist (name (read in) names)
          (setf (gethash name names) name))))))

(defun command-identity (token dialect locale)
  (when (stringp token)
    (let* ((body (string-left-trim "._" token))
           (prefix (subseq token 0 (- (length token) (length body)))))
      (when (member prefix '("" "." "_" "._" "_.") :test #'equal)
        (let ((key (if (or (find #\_ prefix) (equal locale "en_US"))
                       (string-upcase body)
                       (multiple-value-bind (global language) (international-command body dialect)
                         (when (and (equal language locale) (uiop:string-prefix-p "_" global))
                           (subseq global 1))))))
          (values (gethash key *cad-command-names*) (not (null (find #\. prefix)))))))))
