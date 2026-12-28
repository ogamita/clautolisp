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
        ((or (eq actual :unknown)
             (and (eq actual :disabled) (eq required :redefined)))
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

(defun identity-statements (analysis commands)
  (let ((ordered nil))
    (labels ((visit (form)
               (cond ((gethash form commands) (push form ordered))
                     ((equal "PROGN" (operator-name form))
                      (mapc #'visit (rest (form-items form)))))))
      (dolist (forms (reverse (analysis-unit-forms analysis)))
        (mapc #'visit forms)))
    (nreverse ordered)))

(defun identity-neighbours (analysis)
  (let ((table (make-hash-table :test 'eq)))
    (dolist (forms (analysis-unit-forms analysis) table)
      (loop for (form next) on forms when next do (setf (gethash form table) next)))))

(defun check-command-identities (analysis commands pairs dialect contract)
  (let* ((skip (make-hash-table :test 'eq))
         ;; Never carry mutable host state into another analysis or target.
         (rows (copy-tree (getf contract :commands)))
         (locale (getf contract :locale))
         (neighbours (identity-neighbours analysis))
         (ordered (identity-statements analysis commands))
         (linear (= (length ordered) (hash-table-count commands))))
    (labels ((forget-state (reason)
               (coverage-gap analysis reason)
               (dolist (row rows) (setf (third row) :unknown)))
             (change-state (name answers)
               (let ((target (string-literal (first answers))))
                 (if (and linear target (null (rest answers)))
                     (let ((row (assoc (command-identity target dialect locale) rows :test #'equal)))
                       (when row
                         (setf (third row) (if (equal name "UNDEFINE") :disabled :native))))
                     (forget-state "ALV-CMD-003 unresolved command management target")))))
      ;; A conditional call or a called function can change the normal binding
      ;; between any two statements. Only forced native dispatch remains certain.
      (unless linear
        (forget-state "ALV-CMD-003 command outside a direct statement"))
      (loop for (form next) on ordered
            for (driver args) = (gethash form commands)
            for token = (string-literal (first args))
            when (and args (not (eq :answer (gethash form pairs))))
              do (multiple-value-bind (name forced) (command-identity token dialect locale)
                   (let* ((row (assoc name rows :test #'equal))
                          (actual (if row
                                      (report-command-identity analysis contract form driver
                                                               dialect row forced)
                                      (when forced :native))))
                     (when (and row (not (eq actual :native)))
                       (setf (gethash form skip) t))
                     (cond
                       ((null token) (forget-state "ALV-CMD-003 unresolved command name"))
                       ((member name '("UNDEFINE" "REDEFINE") :test #'equal)
                        (cond
                          ((eq actual :native)
                           (let ((following (gethash next commands)))
                             (if (and (null (rest args)) (equal driver "COMMAND")
                                      (equal (first following) "COMMAND")
                                      (eq next (gethash form neighbours)))
                                 (progn
                                   (setf (gethash next pairs) :answer)
                                   (change-state name (second following)))
                                 (change-state name (rest args)))))
                          ((not (eq actual :redefined))
                           (forget-state "ALV-CMD-003 unverified management command")))))))))
    skip))
