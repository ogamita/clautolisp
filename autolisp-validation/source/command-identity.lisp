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

(defun report-command-identity (analysis contract form driver dialect row forced)
  (destructuring-bind (name required normal) row
    (let ((actual (if forced :native normal))
          (span (object-span (second (form-items form)))))
      (cond
        ((eq actual :unknown)
         (coverage-gap analysis (format nil "ALV-CMD-003 unknown dispatch for ~A" name)))
        ((not (eq required actual))
         (let ((replacement (cond ((eq required :native) (concatenate 'string "_." name))
                                  ((eq normal :redefined) (concatenate 'string "_" name)))))
           (add-finding
            analysis "ALV-CMD-003"
            (format nil "Contract ~A requires ~A ~A but dispatch is ~A"
                    (getf contract :name) (string-downcase required) name (string-downcase actual))
            :severity :warning :span span
            :suggestions
            (when replacement
              (list (append (list :id "COMMAND-IDENTITY" :driver driver
                                  :target (string-downcase dialect)
                                  :expression (format nil "~S" replacement)
                                  :evidence (list (getf contract :name) "cador/data/cad-commands.sexp")
                                  :assumptions (list "command-name position" "project dispatch state"))
                            (migration-location span span))))))))
      actual)))

(defun check-command-identities (analysis commands pairs dialect contract)
  (let ((skip (make-hash-table :test 'eq))
        (rows (copy-tree (getf contract :commands)))
        (locale (getf contract :locale))
        (visited 0))
    (labels ((visit (form)
               (let ((call (gethash form commands)))
                 (cond
                   (call
                    (incf visited)
                    (when (and (second call) (not (eq :answer (gethash form pairs))))
                      (let ((token (string-literal (first (second call)))))
                        (multiple-value-bind (name forced) (command-identity token dialect locale)
                          (let ((row (assoc name rows :test #'equal)))
                            (cond
                              ((null token)
                               (coverage-gap analysis "ALV-CMD-003 unresolved command name"))
                              ((and row (not (eq :native (report-command-identity
                                                          analysis contract form (first call)
                                                          dialect row forced))))
                               ;; Native prompt data cannot describe a replacement.
                               (setf (gethash form skip) t))))))))
                   ((equal "PROGN" (operator-name form))
                    (mapc #'visit (rest (form-items form))))))))
      (dolist (forms (reverse (analysis-unit-forms analysis)))
        (mapc #'visit forms))
      (when (< visited (hash-table-count commands))
        (coverage-gap analysis "ALV-CMD-003 command outside a direct statement")))
    skip))
