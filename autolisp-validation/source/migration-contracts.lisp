(in-package #:clautolisp.alv)

;; Independent allowlist. Inventory additions cannot authorize new rewrites.
(defparameter *migration-recipes*
  (let* ((data (registry-data (getf *registry* :command-alternatives)))
         (entries (getf (rest data) :entries)))
    (assert (and (eq (first data) :alv-command-alternatives) (eql 2 (getf (rest data) :schema))))
    (loop for (id command variable) in
          '(("ORTHO-EXPLICIT" "ORTHO" "ORTHOMODE")
            ("GRID-EXPLICIT" "GRID" "GRIDMODE")
            ("SNAP-EXPLICIT" "SNAP" "SNAPMODE")
            ("LIMITS-CHECK" "LIMITS" "LIMCHECK")
            ("ERASE-SINGLE" "ERASE" nil))
          for entry = (find id entries :test #'equal :key (lambda (e) (getf e :id)))
          do (assert (and (equal command (getf entry :command))
                          (eq :candidate (getf entry :status))
                          (eq :autolisp (getf entry :family))
                          (equal (getf entry :drivers) '(:command :command-s :vl-cmdf))
                          (equal (getf entry :trace) (if variable '("ON-OFF") '("ENTITY" "END")))
                          (equal (getf entry :apis) (if variable '("setvar") '("entdel")))))
          collect (list (concatenate 'string "_." command) entry variable))))

(defparameter *command-assumptions*
  '("idle" "same-document" "unmodified-apis" "writable" "success"
    "no-reactors" "no-undo-observers" "no-command-observers"))
(defparameter *erase-assumptions*
  '("no-oops" "no-selection-observers" "unlocked"))

(defun point-name-p (name)
  (and (stringp name) (plusp (length name))
       (not (member name '("T" "NIL" "PAUSE") :test #'equal))
       (char<= #\A (char name 0) #\Z)
       (every (lambda (c) (or (char<= #\A c #\Z) (char<= #\0 c #\9) (char= c #\_))) name)))

;; Each vendor row requires a matching observation for each driver.
;; No fallback to Cador, a different platform or another product release.
(defparameter *vendor-traces*
  '(("_.ERASE" :command :command-s :vl-cmdf)
    ("_.GRID" :command :command-s :vl-cmdf)
    ("_.SNAP" :command :command-s :vl-cmdf)
    ("_.LIMITS" :command :command-s :vl-cmdf)
    ("_.ORTHO" :command :command-s :vl-cmdf)))

(defparameter *migration-targets*
  '(("clautolisp" "cador" "2.6.218" "macos" "tests/migration-probe.lsp")
    ("autocad-2022" "accoreconsole" "S.203.0.0" "windows" "tests/autocad-2022-S.203.0.0-windows.txt")
    ("bricscad-v25" "bricscad" "25.2.05" "windows" "tests/bricscad-v25-25.2.05-windows.txt")
    ("bricscad-v27" "bricscad" "27.1.05" "windows" "tests/bricscad-v27-27.1.05-windows.txt" nil ("_.ORTHO"))
    ("bricscad-v27" "bricscad" "27.1.07" "windows" "tests/bricscad-v27-27.1.07-windows.txt" nil ("_.ORTHO"))
    ("bricscad-v26" "bricscad" "26.2.7" "macos" "tests/bricscad-migration.txt"
     "tests/bricscad-erase.txt")))

(defun migration-target (policy dialect)
  (let ((key (list dialect (getf policy :host) (getf policy :version) (getf policy :platform))))
    (find key *migration-targets* :test #'equal :key (lambda (row) (subseq row 0 4)))))

(defun migration-proof (policy dialect driver tokens ignored)
  "Check one resolved pure trace. Caller proves binding provenance and API identity."
  (destructuring-bind (&optional command entry variable)
      (assoc (first tokens) *migration-recipes* :test #'equal)
    (let* ((target (migration-target policy dialect))
           (vendor (not (equal (second target) "cador")))
           (facts (if variable *command-assumptions*
                      (append *command-assumptions* *erase-assumptions*
                              (when vendor '("no-preselection")))))
           (arg (second tokens))
           (bit (cond ((equal arg "_ON") 1) ((equal arg "_OFF") 0))))
      (flet ((reject (why) (return-from migration-proof (values nil why))))
        (unless target
          (reject "Unverified CAD target"))
        (unless (and command (not (member command (seventh target) :test #'equal))
                     (member driver (getf entry :drivers))
                     (or (not vendor)
                         (member driver (cdr (assoc command *vendor-traces* :test #'equal)))))
          (reject "Unverified driver or command"))
        (unless ignored (reject "Command result may be observed"))
        (unless (member "autolisp" (getf policy :preferred-apis '("autolisp")) :test #'equal)
          (reject "No eligible API family"))
        (unless (subsetp facts (getf policy :assume) :test #'equal)
          (reject "Missing command assumptions"))
        (unless (if variable
                    (and bit (= 2 (length tokens)))
                    (and (= 3 (length tokens)) (equal "" (third tokens))
                         (consp arg) (eq :entity (first arg)) (point-name-p (second arg))
                         (member (second arg) (getf policy :live-points) :test #'equal)))
          (reject "Unverified prompt or entity"))
        (list :id (getf entry :id) :command (getf entry :command)
              :driver (symbol-name driver) :target (format nil "~{~A~^/~}" (subseq target 0 4))
              :family "autolisp" :apis (getf entry :apis) :proof "conditional"
              :assumptions (if variable facts (cons (format nil "live-point ~A" (second arg)) facts))
              :evidence (list (or (and (not variable) (sixth target)) (fifth target))
                              "discarded result" command
                              (if variable arg "single POINT and empty terminator"))
              :unmet nil :expression (if variable (format nil "(setvar ~S ~D)" variable bit)
                                        (format nil "(entdel ~A)" (second arg))))))))

(defun migration-location (start end)
  (list :path (clautolisp.autolisp-reader:source-span-source-name start)
        :line (clautolisp.autolisp-reader:source-span-start-line start)
        :column (clautolisp.autolisp-reader:source-span-start-column start)
        :end-line (clautolisp.autolisp-reader:source-span-end-line end)
        :end-column (clautolisp.autolisp-reader:source-span-end-column end)))

(defun erase-observer-p (analysis commands)
  ;; Check the whole input, even across files. The policy cannot dismiss
  ;; direct evidence that the program observes selection or erase history.
  (or (loop for use in (analysis-occurrences analysis)
            thereis (and (eq (occurrence-kind use) :call)
                         (member (occurrence-name use) '("SSGET" "SSGETFIRST" "SSSETFIRST")
                                 :test #'equal)))
      (loop for record being the hash-values of commands
            thereis (loop for value in (second record)
                          for token = (string-literal value)
                          thereis (and token (string-equal "OOPS" (string-left-trim "._'" token)))))))

(defun check-command-migrations (analysis commands)
  ;; Restrict advice to straight-line statements. A body can be reached
  ;; with multiple dynamic environments and inconsistent traces.
  (let* ((policy (getf (analysis-migration analysis) :migration))
         (dialect (string-downcase (clautolisp.autolisp-reader:autolisp-dialect-name
                                    (analysis-dialect analysis))))
         (live (getf policy :live-points))
         (observer (and live (erase-observer-p analysis commands)))
         (idle t))
    (labels
        ((unknown (reason)
           (setf live nil idle nil)
           (coverage-gap analysis reason))
         (token (arg value)
           (cond ((string-literal arg))
                 ((name-of arg)
                  (cond ((and (eq value :unknown) (member (name-of arg) live :test #'equal))
                         (list :entity (name-of arg)))
                        ((string-literal value))))))
         (trace-call (form record following discard-last)
           (destructuring-bind (name values setvar entdel) record
             (let* ((next (first following))
                    (args (rest (form-items form)))
                    (driver (find name '(:command :command-s :vl-cmdf) :test #'string=))
                    (tokens (mapcar #'token args values))
                    (other (gethash next commands))
                    (split (and (eq driver :command) (equal tokens '("_.ORTHO"))
                                (equal "COMMAND" (first other)) (= 1 (length (second other)))
                                (third other))))
               (remhash form commands)
               (when split
                 (remhash next commands)
                 (setf tokens (append tokens (list (token (second (form-items next))
                                                          (first (second other)))))))
               (multiple-value-bind (suggestion reason)
                   (migration-proof policy dialect driver tokens
                                    (or discard-last (if split (rest following) following)))
                 (cond
                   ((not idle) (unknown "Command entry state unknown"))
                   (reason (unknown reason))
                   ((and observer (equal (first tokens) "_.ERASE"))
                    (unknown "Erase history or selection may be observed"))
                   ((not (if (equal (first tokens) "_.ERASE") entdel setvar))
                    (unknown "Replacement API binding unavailable"))
                   (t
                    (when (equal (first tokens) "_.ERASE")
                      (setf live (remove (second (second tokens)) live :test #'equal)))
                    (when split (push "adjacent COMMAND pair" (getf suggestion :evidence)))
                    (add-finding
                     analysis "ALV-CMD-015"
                     (format nil "~A has a programmatic alternative under migration policy"
                             (getf suggestion :command))
                     :severity :warning :span (object-span (first args))
                     :suggestions (list (append suggestion
                                                (migration-location (object-span form)
                                                                     (object-span (if split next form)))))))))
               split)))
         (statements (forms discard-last)
           (loop while forms
                 for form = (pop forms)
                 for record = (gethash form commands)
                 for op = (operator-name form)
                 do (cond
                      (record
                       (when (trace-call form record forms discard-last)
                         (pop forms)))
                      ((equal op "PROGN")
                       (statements (rest (form-items form)) (or forms discard-last)))
                      ((equal op "SETQ")
                       (loop for (var expr) on (rest (form-items form)) by #'cddr
                             do (setf live (remove (name-of var) live :test #'equal))
                                (when (and (proper-form-p expr)
                                           (not (and (equal (operator-name expr) "STRCAT")
                                                     (every #'string-literal (rest (form-items expr)))
                                                     (not (gethash "STRCAT" (analysis-possible-writes analysis))))))
                                  (setf live nil idle nil))))
                      ((and op (not (member op '("DEFUN" "DEFUN-Q") :test #'equal)))
                       (setf live nil idle nil))))))
      (dolist (forms (reverse (analysis-unit-forms analysis)))
        (statements forms nil))
      (when (plusp (hash-table-count commands))
        (coverage-gap analysis "Command outside a discarded straight-line statement")))))
