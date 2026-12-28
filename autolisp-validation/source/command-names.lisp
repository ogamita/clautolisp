(in-package #:clautolisp.alv)

;; Only the repository's generated GETCNAME data is read here. Neither a
;; policy nor an input program can provide a path or a Lisp expression.
(defun command-name-index ()
  (let ((table (make-hash-table :test 'equal))
        (files (directory (merge-pathnames #P"cador/data/getcname/*.sexp"
                                           (asdf:system-source-directory "clautolisp")))))
    (unless files (error "Missing Cador GETCNAME data"))
    (dolist (file files table)
      (with-open-file (in file :external-format :utf-8)
        (with-standard-io-syntax
          (let ((*read-eval* nil))
            (loop for (product . pairs) in (read in)
                  do (loop for (global . local) in pairs
                           do (assert (and (stringp local) (uiop:string-prefix-p "_" global)))
                              (pushnew (list product global (pathname-name file))
                                       (gethash (string-upcase local) table) :test #'equal)))))))))

(defparameter *command-name-index* (command-name-index))

(defun international-command (token dialect)
  ;; Keep transparent and built-in prefixes. A hyphen is part of the name.
  (let* ((name (string-left-trim ".'" token))
         (prefix (subseq token 0 (- (length token) (length name))))
         (product (cond ((uiop:string-prefix-p "BRICSCAD" (symbol-name dialect)) :bricscad)
                        ((uiop:string-prefix-p "AUTOCAD" (symbol-name dialect)) :autocad)))
         ;; Cador GETCNAME version override, BricsCAD V26 macOS.
         (upper (string-upcase name))
         (key (cond ((and (eq dialect :bricscad-v26) (equal upper "ETIRER")) nil)
                    ((and (not (member dialect '(:bricscad-v25 :bricscad-v27)))
                          (equal upper "ÉTIRER")) "ETIRER")
                    (t upper)))
         (rows (gethash key *command-name-index*))
         (matches (if product (remove-if-not (lambda (r) (eq product (first r))) rows) rows))
         (names (remove-duplicates (mapcar #'second matches) :test #'equal)))
    (when (and names (member prefix '("" "." "'" "'.") :test #'equal))
      (if (rest names)
          (values nil :ambiguous)
          (values (concatenate 'string prefix (first names)) (third (first matches)))))))

(defun option-continuations (analysis commands)
  ;; A bare command name and its answers may be supplied by two adjacent
  ;; COMMAND forms. Never combine eager drivers, files or branch paths.
  (let ((pairs (make-hash-table :test 'eq)))
    (dolist (forms (analysis-unit-forms analysis) pairs)
      (loop for (first second) on forms
            for record = (gethash first commands)
            for next = (gethash second commands)
            when (and (equal (first record) "COMMAND") (= 1 (length (second record)))
                      (equal (first next) "COMMAND") (second next)
                      (not (gethash first pairs)))
              do (let* ((name (string-literal (first (second record))))
                        (cmd (and name (option-command name nil))))
                   (when (or (assoc cmd *initial-option-choices* :test #'equal)
                             (member cmd *selection-commands* :test #'equal))
                     (setf (gethash first pairs) second (gethash second pairs) :answer)))))))

(defun check-command-names (analysis commands)
  (let* ((dialect (clautolisp.autolisp-reader:autolisp-dialect-name (analysis-dialect analysis)))
         (pairs (option-continuations analysis commands))
         (contract (getf (analysis-migration analysis) :command-identity-contract))
         (skip (and contract (check-command-identities analysis commands pairs dialect contract))))
    (dolist (form (analysis-command-sites analysis))
      (let* ((items (form-items form))
             (driver (name-of (first items)))
             (arg (second items))
             (occ (gethash (first items) (analysis-indexed-objects analysis)))
             (call (gethash form commands))
             (next (gethash form pairs))
             ;; A literal also permits review of uncalled DEFUN bodies.
             ;; Do not infer a single value from a body's last invocation.
             (token (or (string-literal arg)
                        (and call (not (occurrence-owner occ)) (name-of arg)
                             (string-literal (first (second call)))))))
        (when (and token (not (and skip (gethash form skip))) (not (eq next :answer)) (not (occurrence-binding occ))
                   (not (member driver (analysis-globals analysis) :test #'equal))
                   (not (gethash driver (analysis-possible-writes analysis)))
                   (or call (eq :known-syntax-context (occurrence-certainty occ))))
          (when (and call (target-matches-p dialect :autocad))
            (check-cloud-attachment analysis (rest items) (unless (occurrence-owner occ) (second call))
                                    (getf (analysis-migration analysis) :command-facts)))
          (when (and call (getf (analysis-migration analysis) :command-facts))
            (check-portable-drawing-command analysis dialect (rest items)
                                            (getf (analysis-migration analysis) :command-facts)))
          (when (and call (member dialect '(:autocad-2022 :autocad-2026))
                     (getf (analysis-migration analysis) :save-switch)
                     (equal "SAVE" (protocol-command analysis arg))
                     (plusp (length (string-literal (third items)))))
            (add-finding analysis "ALV-CMD-025"
                         "SAVE leaves the current drawing unchanged. Use SAVEAS to switch drawings"
                         :severity :warning :span (object-span arg)))
          (when (and call (eq dialect :autocad-2026)
                     (equal (getf (analysis-migration analysis) :insert-interface) "blocks-palette")
                     (equal "INSERT" (protocol-command analysis arg))
                     (string-literal (third items)) (protocol-point-p (fourth items)))
            (add-finding analysis "ALV-CMD-022"
                         "INSERT opens the Blocks palette. Use _-INSERT for positional arguments"
                         :severity :warning :span (object-span arg)))
          (multiple-value-bind (replacement locale) (international-command token dialect)
            (let ((options (getf (analysis-migration analysis) :option-locale)))
              (when (and options (not (eq locale :ambiguous)))
                (check-command-options analysis driver (option-command token replacement) options
                                       (if next (rest (form-items next)) (cddr items))
                                       (cond (next (second (gethash next commands)))
                                             ((not (occurrence-owner occ)) (rest (second call)))))))
            (cond
              ((getf (analysis-migration analysis) :skip-names) nil)
              ((eq locale :ambiguous)
               (coverage-gap analysis "Localized command differs across products. Select a vendor dialect"))
              (replacement
               (let ((span (object-span arg)))
                 (add-finding
                  analysis "ALV-CMD-001"
                  (format nil "Use international command name ~S instead of ~S" replacement token)
                  :severity :warning :span span
                  :suggestions
                  (list (append (list :id "INTERNATIONAL-NAME" :driver driver
                                      :expression (format nil "~S" replacement)
                                      :target (string-downcase dialect)
                                      :evidence (list (format nil "cador/data/getcname/~A.sexp" locale))
                                      :assumptions (list "command-name position" "standard command"))
                                (migration-location span span)))))))))))
    (setf (analysis-command-sites analysis) nil)))
