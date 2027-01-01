(in-package #:clautolisp.alv)

;; Arity contracts from AutoLISP Spec 0.14.87 Function Entries.
;; Seed the local surface and documented AutoCAD 2026 core. Other
;; vendor versions only receive individually established contracts.
(defparameter *core-call-signatures*
  '(("1+" . 1) ("1-" . 1) ("ABS" . 1) ("ATOM" . 1)
    ("CAR" . 1) ("CDR" . 1) ("CONS" . 2) ("LENGTH" . 1)
    ("NULL" . 1) ("REVERSE" . 1) ("SQRT" . 1)
    ("NOT" . 1) ("EQ" . 2) ("ZEROP" . 1) ("MINUSP" . 1)
    ("NUMBERP" . 1) ("LISTP" . 1)
    ("=" . :one-or-more) ("/=" . :one-or-more) ("<" . :one-or-more)
    ("<=" . :one-or-more) (">" . :one-or-more) (">=" . :one-or-more)
    ("TYPE" . 1) ("FIX" . 1) ("FLOAT" . 1) ("SIN" . 1) ("COS" . 1)
    ("EXP" . 1) ("EXPT" . 2) ("LOG" . 1) ("ASCII" . 1) ("CHR" . 1)
    ("ATOI" . 1) ("ATOF" . 1) ("ITOA" . 1) ("CADR" . 1) ("LAST" . 1)
    ("ASSOC" . 2) ("MEMBER" . 2) ("NTH" . 2) ("DISTANCE" . 2)
    ("ANGLE" . 2) ("POLAR" . 3) ("STRCAT" . :variadic)
    ("WCMATCH" . 2) ("SUBSTR" :range 2 3) ("STRCASE" :range 1 2) ("RTOS" :range 1 3)
    ("EQUAL" :range 2 3) ("TRANS" :range 3 4)
    ("LIST" . :variadic) ("STRLEN" . :variadic)))

(defstruct common-signature arity)
(defstruct primitive name arity)

;; See builtin-tests.lisp, vla-get-activedocument-resolves-end-to-end.
(defparameter *activex-signatures*
  '(("VLA-GET-ACTIVEDOCUMENT" . 1) ("VLAX-GET-ACAD-OBJECT" . 0)))

(defun dialect-signatures (dialect)
  (case (clautolisp.autolisp-reader:autolisp-dialect-name dialect)
    ((:strict :clautolisp :lax)
     (append '(("TERPRI" :range 0 1) ("APPLY" . 2) ("SET" . 2) ("MAPCAR" :minimum 2) ("PROMPT" . 1) ("EVAL" . 1) ("APPEND" . :variadic)
               ;; AutoLISP Spec function entries. These are arities,
               ;; not claims of platform availability or successful I/O.
               ;; Spec, corresponding function entries. CDDR uses the
               ;; unary CxxR family in autolisp-builtins-core/source/api.lisp.
               ("ALERT" . 1) ("VL-PRINC-TO-STRING" . 1) ("VL-PRIN1-TO-STRING" . 1)
               ("READ" :range 0 1) ("CDDR" . 1) ("CADDR" . 1) ("SUBST" . 3)
               ("VL-STRING-SUBST" :range 3 4) ("VL-SYMBOL-VALUE" . 1)
               ("VL-FILE-SYSTIME" . 1) ("VL-LIST*" . :one-or-more)
               ("TBLSEARCH" :range 2 3)
               ("LOAD" :range 1 2) ("READ-LINE" :range 0 1)
               ("GETENV" . 1) ("VL-CATCH-ALL-APPLY" . 2) ("VL-CATCH-ALL-ERROR-P" . 1)
               ("FINDFILE" . 1) ("REGAPP" . 1) ("VL-LOAD-COM" . 0)
               ("VL-ACAD-DEFUN" . 1) ("VL-DOC-EXPORT" . 1)
               ("VLR-COMMAND-REACTOR" . 2) ("VLR-EDITOR-REACTOR" . 2)
               ("DEFUN-Q-LIST-SET" . 2) ("DEFUN-Q-LIST-REF" . 1))
             *core-call-signatures*))
    (:autocad-2026 (cons '("TERPRI" . 0) *core-call-signatures*))
    (:bricscad-v26 '(("TERPRI" . 0) ("EVAL" . 1) ("CAR" . 1) ("CONS" . 2)
                      ("DEFUN-Q-LIST-SET" . 2) ("DEFUN-Q-LIST-REF" . 1)))
    (otherwise nil)))

(defun accepts-count-p (arity count)
  (cond ((integerp arity) (= count arity))
        ((eq arity :variadic) t)
        ((eq arity :one-or-more) (plusp count))
        ((eq (first arity) :range) (<= (second arity) count (third arity)))
        (t (>= count (second arity)))))

(defun arity-message (name arity count)
  (cond ((integerp arity)
         (format nil "~A expects ~D argument~:P, got ~D" name arity count))
        ((and (consp arity) (eq :range (first arity)))
         (format nil "~A expects ~D to ~D arguments, got ~D" name (second arity) (third arity) count))
        (t (format nil "~A expects at least ~D argument~:P, got ~D"
                   name (if (consp arity) (second arity) 1) count))))

(defstruct external-call arity effects)

(defun call-arity (target)
  (typecase target
    (definition (definition-arity target))
    (common-signature (common-signature-arity target))
    (external-call (external-call-arity target))
    (primitive (primitive-arity target))))

;; :UNKNOWN is distinct from the known AutoLISP NIL. Other values are
;; inert reader objects, callable descriptions, or :NON-NIL for truth only.
(defun cell-result (cell)
  (if (and cell (abstract-cell-value-known-p cell))
      (abstract-cell-value cell)
      :unknown))

(defun store-result (cell result)
  (write-abstract-cell-value cell result :known-p (not (eq result :unknown)))
  result)

(defun literal-result (object)
  (if (or (named-p object "NIL")
          (and (proper-form-p object) (null (form-items object))))
      nil
      object))

(defstruct string-choices texts)

(defun possible-strings (value)
  (cond ((string-choices-p value) (string-choices-texts value))
        ((string-literal value) (list (string-literal value)))))

(defun concatenate-choices (arguments form)
  ;; Widen the entire product on overflow. A truncated set could wrongly
  ;; prove that every possible LOAD defines the same function.
  (let ((prefixes (list "")))
    (dolist (arg arguments)
      (let ((texts (possible-strings arg)) next)
        (unless texts (return-from concatenate-choices :unknown))
        (dolist (prefix prefixes)
          (dolist (text texts)
            (when (> (+ (length prefix) (length text)) 256)
              (return-from concatenate-choices :unknown))
            (pushnew (concatenate 'string prefix text) next :test #'equal)
            (when (> (length next) 16) (return-from concatenate-choices :unknown))))
        (setf prefixes (nreverse next))))
    (if (rest prefixes)
        (make-string-choices :texts prefixes)
        (clautolisp.autolisp-reader.internal:make-string-object
         :span (object-span form) :value (first prefixes)))))

(defun join-result (left right)
  (cond ((eq left right) left)
        ((or (eq left :unknown) (eq right :unknown) (null left) (null right)) :unknown)
        ((and (possible-strings left) (possible-strings right))
         (let ((texts (remove-duplicates (append (possible-strings left) (possible-strings right))
                                         :test #'equal :from-end t)))
           (cond ((equal texts (possible-strings left)) left)
                 ((equal texts (possible-strings right)) right)
                 ((<= (length texts) 16) (make-string-choices :texts texts))
                 (t :non-nil))))
        (t :non-nil)))



(defun builtin-result (name arguments)
  (cond
    ;; Error-processing catalogue case 402, AutoCAD 2022 and BricsCAD V25/V26.
    ((and (string= name "COMMAND-S") (null arguments)) nil)
    ((string= name "LIST") (when arguments (make-known-list :elements arguments)))
    ((member name '("NULL" "NOT") :test #'string=)
     (case (first arguments)
       (:unknown :unknown)
       ((nil) :non-nil)
       (otherwise nil)))
    (t :unknown)))

;; Namespace writes replace cells. Frame writes mutate shared cells, so
;; restore their contents in place to preserve caller/callee aliases.
(defstruct branch-state namespace locals result)

(defun save-branch (namespace frames result)
  (let ((globals (make-hash-table :test 'equal))
        (locals nil))
    (maphash (lambda (name cell) (setf (gethash name globals) cell)) namespace)
    (dolist (frame frames)
      (loop for cell being the hash-values of (invocation-frame-cells frame)
            do (push (cons cell (cell-result cell)) locals)))
    (make-branch-state :namespace globals :locals locals :result result)))

(defun restore-branch (state)
  (loop for (cell . value) in (branch-state-locals state)
        do (store-result cell value))
  (branch-state-namespace state))

(defun merge-branch (state namespace frames result)
  ;; Destructively intersect an accumulated set of exits with one more.
  (unless state
    (return-from merge-branch (save-branch namespace frames result)))
  (let ((globals (branch-state-namespace state)))
    (maphash
     (lambda (name old)
       (let ((new (gethash name namespace)))
         (unless (eq old new)
           (let* ((left (cell-result old)) (right (cell-result new))
                  (arity (call-arity left)))
             (cond
               ((null new) (remhash name globals))
               ((eq left right) nil)
               ((and (integerp arity) (eql arity (call-arity right)))
                ;; The signature survives, but neither body is unique.
                (setf (gethash name globals)
                      (make-abstract-cell :value (make-common-signature :arity arity)
                                          :value-known-p t)))
               (t
                (let ((cell (make-abstract-cell)))
                  (store-result cell (join-result left right))
                  (setf (gethash name globals) cell))))))))
     globals))
  (loop for entry in (branch-state-locals state)
        do (setf (cdr entry) (join-result (cdr entry) (cell-result (car entry)))))
  (setf (branch-state-result state) (join-result (branch-state-result state) result))
  state)

(defun same-loop-state-p (snapshot namespace result)
  (let ((previous (branch-state-namespace snapshot)))
    (and (eq result (branch-state-result snapshot))
         (= (hash-table-count previous) (hash-table-count namespace))
         (loop for name being the hash-keys of previous using (hash-value old)
               for new = (gethash name namespace)
               always (and new (eq (cell-result old) (cell-result new))))
         (loop for (cell . value) in (branch-state-locals snapshot)
               always (eq value (cell-result cell))))))

(defun resolve-calls (analysis load-reader load-files)
  ;; Follow invocations rooted in the supplied files.
  ;; A declaration can correspond to many cells, one per invocation.
  (let ((namespace (make-hash-table :test 'equal))
        (objects (analysis-indexed-objects analysis))
        (reported (make-hash-table :test 'eq))
        (commands (when (analysis-migration analysis) (make-hash-table :test #'eq)))
        ;; Historical candidates are may-edges only. They never enter
        ;; lookup, arity verdicts, migration advice or executable data.
        (lost (make-hash-table :test 'equal))
        (preserved (advanced-option analysis :preserved-functions))
        (uncertain nil)
        (loading nil)
        (runtime-plans (make-hash-table :test 'equal))
        (generated 0)
        (remaining (advanced-option analysis :max-visits)))
    (loop for (name . arity) in (append (dialect-signatures (analysis-dialect analysis))
                                         (when (or commands (analysis-advanced analysis))
                                           '(("COMMAND" . :variadic) ("COMMAND-S" . :variadic)
                                             ("VL-CMDF" . :variadic)))
                                         (when commands '(("ENTDEL" . 1) ("SETVAR" . 2)))
                                         (when (analysis-advanced analysis)
                                           '(("+" . :variadic) ("-" . :variadic) ("/" . :variadic)
                                             ("CLOSE" . 1) ("OPEN" :range 2 3) ("GETINT" :range 0 1)
                                             ("SETVAR" . 2) ("GETVAR" . 1) ("PRINC" :range 0 2))))
          do (setf (gethash name namespace)
                   (make-abstract-cell :value (make-primitive :name name :arity arity)
                                       :value-known-p t)))
    (dolist (name (analysis-globals analysis))
      (setf (gethash name namespace) (make-abstract-cell)))
    (labels
        ((invalidate (frames &optional (reason "Unresolved operator or execution effects"))
           (when reason (coverage-gap analysis reason))
           ;; Only the current global callable may be protected. Explicit
           ;; writes and dynamic bindings still follow normal lookup.
           (maphash (lambda (name cell)
                      (let* ((value (cell-result cell))
                             (callable (or (definition-p value) (primitive-p value))))
                        (unless (and callable (member name preserved :test #'string-equal))
                          (when callable (pushnew value (gethash name lost)))
                          (remhash name namespace))))
                    namespace)
           (dolist (frame frames)
             (loop for cell being the hash-values of (invocation-frame-cells frame)
                   for old = (cell-result cell)
                   when (definition-p old) do (pushnew old (gethash cell lost))
                   do (store-result cell :unknown)))
           :unknown)
         (lookup (object frames caller)
           (let ((occurrence (gethash object objects)))
             (when occurrence
               (multiple-value-bind (cell origin)
                   (resolve-dynamic-cell (occurrence-name occurrence) frames namespace
                                         :complete-chain-p t)
                 (when (and (analysis-require-declarations analysis)
                            (not (eq origin :frame))
                            (not (member (occurrence-name occurrence) (analysis-globals analysis)
                                         :test #'equal)))
                   (let ((name (occurrence-name occurrence)))
                     (case (occurrence-kind occurrence)
                       (:read
                        (unless cell
                          (add-finding analysis "ALV-BIND-001"
                                       (format nil "~A has no declared supplier" name)
                                       :severity :warning :span (object-span object))))
                       (:write
                        (add-finding analysis "ALV-BIND-002"
                                     (format nil "Write to undeclared global ~A" name)
                                     :severity :warning :span (object-span object))))))
                 (let ((use (make-resolution :occurrence occurrence :cell cell
                                             :origin origin :caller caller)))
                   (push use (analysis-resolutions analysis))
                   use)))))
         (sequence-of (forms frames caller)
           (let ((result nil))
             (dolist (form forms result)
               (setf result (visit form frames caller)))))
         (visit-entry (name)
           ;; Each external caller starts after initialization. Isolate
           ;; global cells and candidate histories across independent calls.
           (let* ((initial namespace) (history lost)
                  (target (cell-result (gethash name initial))))
             (unless (and (definition-p target) (integerp (definition-arity target)))
               (return-from visit-entry
                 (coverage-gap analysis (format nil "Unresolved entry point ~A" name))))
             (setf namespace (make-hash-table :test 'equal)
                   lost (make-hash-table :test 'equal))
             (maphash (lambda (k v) (setf (gethash k namespace) (copy-abstract-cell v))) initial)
             (maphash (lambda (k v) (setf (gethash k lost) v)) history)
             (let* ((frame (make-frame-for-definition target))
                    (args (make-list (definition-arity target) :initial-element :unknown)))
               (setf (invocation-frame-arguments frame) args)
               (record-invocation analysis target args
                                  (sequence-of (definition-body target) (list frame) nil)))
             (setf namespace initial lost history)))
         (strcat-binding-p (name frames)
           (and (equal name "STRCAT")
                (let ((value (cell-result (resolve-dynamic-cell name frames namespace
                                                               :complete-chain-p t))))
                  (and (primitive-p value) (equal (primitive-name value) name)))))
         (opaque-recursion (target use frames)
           (let ((span (occurrence-span use)))
             (invalidate frames
                         (format nil "Uncertain recursive effects in ~A via ~A at ~A:~D:~D"
                                 (or (definition-name target) "LAMBDA") (occurrence-name use)
                                 (source-of span)
                                 (clautolisp.autolisp-reader:source-span-start-line span)
                                 (clautolisp.autolisp-reader:source-span-start-column span)))))
         (recursive-effects (target frames)
           (coverage-gap analysis "Recursive effects approximated")
           ;; Close the may-write set over reachable source callees. A
           ;; recursive invocation gets fresh locals, while free writes
           ;; can reach cells on the active chain.
           (let ((seen nil) (writes nil))
             (loop with pending = (list target)
                   while pending
                   for definition = (pop pending)
                   unless (member definition seen)
                     do (push definition seen)
                        (dolist (use (analysis-occurrences analysis))
                          (when (eq definition (occurrence-owner use))
                            (let ((name (occurrence-name use)))
                              (case (occurrence-kind use)
                                ((:write :definition-write)
                                 (unless (occurrence-binding use)
                                   (pushnew name writes :test #'equal)))
                                (:call
                                 (let* ((local (resolve-dynamic-cell name frames namespace))
                                        (cell (or local (gethash name namespace)))
                                        (callee (if cell (cell-result cell) (external-provider name))))
                                   ;; A free reference to the same enclosing
                                   ;; local function closes the existing cycle.
                                   (when (or (occurrence-binding use)
                                             (and local (not (eq callee target))))
                                     (return-from recursive-effects (opaque-recursion target use frames)))
                                   (cond ((definition-p callee) (push callee pending))
                                         ((and (external-call-p callee) (external-call-effects callee))
                                          (dolist (key (getf (external-call-effects callee) :writes))
                                            (pushnew (string-upcase key) writes :test #'equal)))
                                         ((and (primitive-p callee) (member name '("SET" "MAPCAR" "LOAD" "EVAL" "VL-CATCH-ALL-APPLY"
                                                                               "DEFUN-Q-LIST-SET" "VL-LOAD-COM") :test #'equal))
                                          (return-from recursive-effects (opaque-recursion target use frames)))
                                         ((and (primitive-p callee) (equal name "APPLY")
                                               (not (and (strcat-binding-p (occurrence-apply-name use) frames)
                                                         (not (gethash "STRCAT" (analysis-possible-writes analysis)))
                                                         (not (gethash "FUNCTION" namespace))
                                                         (not (resolve-dynamic-cell "FUNCTION" frames namespace)))))
                                          (return-from recursive-effects (opaque-recursion target use frames)))
                                         ((not (primitive-p callee))
                                          (return-from recursive-effects (opaque-recursion target use frames)))))))))))
             (apply-writes writes frames)))
         (sink-gap (form frames id)
           (add-finding analysis id "Unresolved executable list or exhausted code budget"
                        :severity :warning :span (object-span form))
           (invalidate frames "Unresolved executable data"))
         (generated-callable (value head form)
           (let ((code (materialize-code value (object-span form))))
             (when (and (proper-form-p code) (proper-form-p (first (form-items code)))
                        (<= (incf generated) 128))
               (let ((span (object-span code)))
                 (index-generated analysis
                                  (code-list (list* (code-symbol "DEFUN-Q" span)
                                                    (code-symbol (name-of head) span)
                                                    (form-items code)) span) form)))))
         (load-one (path frames caller)
           (let ((forms (and path load-reader (funcall load-reader path))))
             (cond ((null forms) (invalidate frames "External LOAD may change bindings"))
                   ((or (member forms loading) (>= (length loading) 64))
                    (invalidate frames "Recursive or excessive LOAD chain"))
                   (t (push forms loading)
                      (unwind-protect (sequence-of forms frames caller) (pop loading))))))
         (load-project (file frames caller)
           (let ((plan (or (gethash file runtime-plans)
                           (setf (gethash file runtime-plans) (runtime-project-plan analysis file)))))
             (cond ((null plan) (invalidate frames "Invalid runtime project"))
                   ((some #'cdr (getf plan :namespaces))
                    (invalidate frames "Runtime project requires a separate namespace"))
                   ((getf plan :assumptions)
                    (invalidate frames "Unverified runtime project provider"))
                   (t
                    (dolist (member (getf plan :files))
                      (load-one member frames caller))
                    ;; A source manifest gives no contract for the compiled
                    ;; module's return value.
                    :unknown))))
         (source-load (file form frames caller use)
           (let* ((names (possible-strings file))
                  (path (clautolisp.autolisp-reader:source-span-source-name (object-span form)))
                  (site (and path
                             (find (list path
                                         (clautolisp.autolisp-reader:source-span-start-line (object-span form))
                                         (clautolisp.autolisp-reader:source-span-start-column (object-span form)))
                                   (advanced-option analysis :load-sites) :key #'butlast :test #'equal)))
                  (paths (loop for name in names collect (and load-reader (static-load-path path name))))
                  (missing (loop for name in names for p in paths unless p collect name))
                  (candidates (cond ((and names (null missing)) paths)
                                    (load-files (union (remove nil paths) load-files :test #'equal))
                                    (t paths))))
             ;; A site supplies the runtime source only at this exact
             ;; unresolved LOAD. Keep automatic resolution authoritative.
             (when (and load-reader (stringp (fourth site)) (not (some #'identity paths)))
               (let* ((source (merge-pathnames (fourth site) (uiop:pathname-directory-pathname path)))
                      (file (when (uiop:file-exists-p source) (namestring (truename source)))))
                 (return-from source-load
                   (if (and file (descriptor-p file))
                       (load-project file frames caller)
                       (load-one file frames caller)))))
             (when (and (not load-files) (or (not names) (and (rest names) missing))
                        (not (gethash form reported)))
               (setf (gethash form reported) '(:dynamic-load))
               (add-finding analysis "ALV-PROJ-006"
                            (format nil "Dynamic LOAD path~@[ (~{~A~^, ~})~]. Supply each possible source with --load-file FILE"
                                    missing)
                            :span (object-span form) :severity :warning))
             ;; A declared bound applies to every unresolved alternative
             ;; at this site. Never replace available source with a contract.
             (when (and (consp (fourth site)) (not (some #'identity candidates)))
               (setf (resolution-load-effects use) (fourth site))
               (return-from source-load (apply-writes (second (fourth site)) frames)))
             (if (null (rest candidates))
                 (load-one (first candidates) frames caller)
                 ;; Only what survives all exits is known afterwards.
                 (let ((entry (save-branch namespace frames nil)) exits)
                   (dolist (candidate candidates)
                     (setf namespace (restore-branch entry))
                     (setf namespace (branch-state-namespace (save-branch namespace frames nil)))
                     (let ((result (load-one candidate frames caller)))
                       (setf exits (merge-branch exits namespace frames result))))
                   (setf namespace (restore-branch exits))
                   (branch-state-result exits)))))
         (callback-definition (value form frames)
           (cond ((definition-p value) value)
                 ((and (proper-form-p value) (named-p (first (form-items value)) "LAMBDA")
                       (not (gethash "LAMBDA" namespace))
                       (not (resolve-dynamic-cell "LAMBDA" frames namespace)))
                  (let ((d (or (gethash value objects)
                               (and (<= (incf generated) 128) (index-generated analysis value form)))))
                    (and (definition-p d) d)))))
         (map-callback (values form frames use)
           (let* ((lists (mapcar (lambda (value)
                                   (let ((xs (code-elements value)))
                                     (if (and (consp xs) (not (known-list-p value)))
                                         (mapcar #'literal-result xs) xs)))
                                 (rest values)))
                  (known (not (member :unknown lists)))
                  (d (unless (member nil lists) (callback-definition (first values) form frames))))
             (when (member nil lists) (return-from map-callback nil))
             (unless (and d (definition-arity d)
                          (accepts-count-p (definition-arity d) (length lists)))
               (return-from map-callback (invalidate frames "Unresolved MAPCAR callback")))
             (let ((results nil))
               (loop-paths form frames
                           (lambda ()
                             (let* ((args (if known (mapcar #'car lists)
                                              (make-list (length lists) :initial-element :unknown)))
                                    (value (invoke d args frames use)))
                               (when known
                                 (push value results)
                                 (setf lists (mapcar #'cdr lists)))
                               :unknown))
                           :count (and known (reduce #'min lists :key #'length))
                           :varying-elements known)
               (if known (make-known-list :elements (nreverse results)) :unknown))))
         (primitive-call (name values form frames caller use)
           ;; Retain only resolved primitives, with the API binding at this call.
           (when (and commands (member name '("COMMAND" "COMMAND-S" "VL-CMDF") :test #'equal))
             (flet ((original (api)
                      (let ((value (cell-result (resolve-dynamic-cell api frames namespace :complete-chain-p t))))
                        (and (primitive-p value) (equal api (primitive-name value))))))
               (setf (gethash form commands)
                     (list name values (original "SETVAR") (original "ENTDEL")))))
           (let ((v (first values)))
             (cond
               ((equal name "VL-LOAD-COM")
                (loop for (api . arity) in *activex-signatures*
                      unless (or (gethash api namespace) (gethash api lost)
                                 (gethash api (analysis-possible-writes analysis))
                                 (external-provider api))
                        do (setf (gethash api namespace)
                                 (make-abstract-cell :value-known-p t
                                                     :value (make-primitive :name api :arity arity))))
                nil)
               ((equal name "LOAD") (source-load v form frames caller use))
               ((equal name "SET")
                (let ((key (name-of v)) (result (second values)))
                  (unless key (return-from primitive-call (invalidate frames "Dynamic SET target")))
                  (setf (gethash key (analysis-possible-writes analysis)) t)
                  (let ((cell (resolve-dynamic-cell key frames namespace)))
                    (if cell (store-result cell result)
                        (let ((new (make-abstract-cell)))
                          (store-result new result)
                          (setf (gethash key namespace) new))))
                  result))
               ((equal name "MAPCAR") (map-callback values form frames use))
               ((equal name "APPLY")
                ;; Resolve after both operands, since the argument list
                ;; computation can replace the function designator.
                (let ((items (code-elements (second values))))
                  (cond
                    ((strcat-binding-p (name-of v) frames)
                     (if (consp items) (concatenate-choices items form) :unknown))
                    ((listp items)
                     (let* ((d (callback-definition v form frames))
                            (arity (and d (definition-arity d))))
                       (cond ((null arity) (invalidate frames "Unknown APPLY callback"))
                             ((not (accepts-count-p arity (length items)))
                              (add-finding analysis "ALV-CALL-002"
                                           (arity-message "APPLY lambda" arity (length items))
                                           :span (object-span form))
                              :unknown)
                             (t (invoke d (if (known-list-p (second values)) items
                                              (mapcar #'literal-result items))
                                        frames use)))))
                    (t (invalidate frames "Indirect APPLY effects")))))
               ((equal name "VL-CATCH-ALL-APPLY")
                (invalidate frames "Indirect VL-CATCH-ALL-APPLY effects"))
               ((and (equal name "STRCAT") values) (concatenate-choices values form))
               ((equal name "EVAL")
                (let ((code (materialize-code v (object-span form))))
                  (if (or (eq code :unknown) (> (incf generated) 128))
                      (sink-gap form frames "ALV-CALL-007")
                      (progn (index-generated analysis code form) (visit code frames caller)))))
               ((equal name "DEFUN-Q-LIST-SET")
                (if (and (name-of v) (not (eq :frame (nth-value 1
                                          (resolve-dynamic-cell (name-of v) frames namespace)))))
                    (progn
                      ;; A replaced definition is not a missing entry point.
                      (let ((old (cell-result (gethash (name-of v) namespace))))
                        (when (definition-p old) (pushnew old (analysis-replaced analysis))))
                      (setf (gethash (name-of v) namespace)
                            (make-abstract-cell :value (or (generated-callable (second values) v form)
                                                            :unknown-body) :value-known-p t))
                      v)
                    (invalidate frames)))
               ((equal name "DEFUN-Q-LIST-REF")
                (let ((d (cell-result (gethash (name-of v) namespace))))
                  (if (and (definition-p d) (eq :defun-q (definition-kind d)))
                      (definition-list-body d) :unknown)))
               ((member name '("CONS" "APPEND" "CAR" "CDR") :test #'equal)
                (transform-list name values))
               (t (builtin-result name values)))))
         (external-provider (name)
           ;; Contracts describe providers outside this program, never
           ;; substitutes for a local cell or a possibly replaced binding.
           (unless (or (gethash name lost) (gethash name (analysis-possible-writes analysis)))
             (let ((row (assoc name (advanced-option analysis :external-functions)
                               :test #'string-equal)))
               (when row
                 (make-external-call :arity (second row) :effects (cddr row))))))
         (external-effects (target frames)
           (unless (external-call-effects target)
             (return-from external-effects (invalidate frames "External provider effects unknown")))
           (apply-writes (getf (external-call-effects target) :writes) frames))
         (apply-writes (names frames)
           (dolist (name names)
             (let ((key (string-upcase name)))
               (multiple-value-bind (cell origin)
                   (resolve-dynamic-cell key frames namespace :complete-chain-p t)
                 (if (eq origin :frame)
                     (store-result cell :unknown)
                     (setf (gethash key namespace) (make-abstract-cell))))))
           :unknown)
         (direct-call (form head args frames caller &optional literal)
           (let* ((use (lookup head frames caller))
                  (cell (resolution-cell use))
                  (value (or literal (cell-result cell)))
                  (target (cond ((or (proper-form-p value) (known-list-p value))
                                 (generated-callable value head form))
                                ((or (definition-p value) (eq :namespace (resolution-origin use))) value)
                                ((null cell) (external-provider (name-of head)))))
                  (arity (call-arity target)))
             (when (and literal cell) (return-from direct-call (invalidate frames)))
             (when arity (setf (resolution-target use) target))
             (cond
               ;; Unknown operators may consume unevaluated operands and
               ;; change any global, including previously known functions.
               ((and (eq :frame (resolution-origin use)) (null value)
                     (eq :bricscad-v26 (clautolisp.autolisp-reader:autolisp-dialect-name
                                        (analysis-dialect analysis)))
                     (definition-p (cell-result (gethash (name-of head) namespace))))
                (add-finding analysis "ALV-CALL-003" "NIL dynamic binding masks a function"
                             :span (object-span form))
                :unknown)
               ((eq target :unknown-body) (sink-gap form frames "ALV-CALL-107"))
               ((null arity)
                (let* ((name (name-of head))
                       ;; A dynamic declaration is not the binding. Use
                       ;; the invocation cell to isolate different calls.
                       (candidates (cond ((null cell) (gethash name lost))
                                         ((eq value :unknown) (gethash cell lost)))))
                  (if candidates
                      (progn
                        (setf (resolution-candidates use) candidates)
                        (pushnew name uncertain :test #'equal)
                        (invalidate frames nil))
                      (invalidate frames
                                  (format nil (if (and (null cell) (assoc name *activex-signatures* :test #'equal))
                                                  "ActiveX initialization unconfirmed for ~A"
                                                  "Unresolved call to ~A")
                                          name)))))
               ((not (accepts-count-p arity (length args)))
                (unless (member arity (gethash form reported) :test #'equal)
                  (push arity (gethash form reported))
                  (add-finding analysis "ALV-CALL-002"
                               (arity-message (name-of head) arity (length args))
                               :span (object-span form)))
                (when (some #'proper-form-p args) (invalidate frames))
                :unknown)
               (t
                (let ((values (loop for arg in args collect (visit arg frames caller))))
                  (cond
                    ((external-call-p target) (external-effects target frames))
                    ((primitive-p target) (primitive-call (primitive-name target) values form frames caller use))
                    ((and (definition-p target) (not literal)
                          (not (eq value (cell-result
                                           (resolve-dynamic-cell (name-of head) frames namespace
                                                                 :complete-chain-p t)))))
                     ;; Operand evaluation can replace the selected definition.
                     ;; Its body cannot be treated as definitely invoked.
                     (setf (resolution-target use) nil
                           (resolution-candidates use) (list target))
                     (pushnew (name-of head) uncertain :test #'equal)
                     (invalidate frames nil))
                    (t (invoke target values frames use))))))))
         (invoke (target values frames use)
           (cond
             ((or (typep target 'common-signature) (>= (length frames) 64))
              (invalidate frames))
             ((some (lambda (frame)
                      (and (eq target (invocation-frame-definition frame))
                           (equal values (invocation-frame-arguments frame))))
                    frames)
              (recursive-effects target frames))
             (t
              (let ((frame (make-frame-for-definition target)))
                (setf (invocation-frame-arguments frame) values)
                (loop with pending = values
                      for binding in (definition-bindings target)
                      until (eq :local (binding-kind binding))
                      do (store-result
                          (gethash (binding-name binding) (invocation-frame-cells frame))
                          (if (eq :rest (binding-kind binding))
                              (when pending (make-known-list :elements pending))
                              (pop pending))))
                (record-invocation analysis target values
                                   (sequence-of (definition-body target) (cons frame frames) use))))))
         (assign (symbol value frames caller)
           (let ((result (visit value frames caller))
                 (use (lookup symbol frames caller)))
             (cond
               ((null use) (invalidate frames))
               ((eq :frame (resolution-origin use))
                (store-result (resolution-cell use) result))
               (t
                ;; A lambda value carries its declaration, never a captured frame.
                (let ((cell (make-abstract-cell)))
                  (setf (gethash (name-of symbol) namespace) cell
                        (resolution-cell use) cell
                        (resolution-origin use) :namespace)
                  (store-result cell (if (and (call-arity result) (not (definition-p result))) :unknown result))
                  result)))))
         (conjunction (args frames caller)
           ;; A false operand exits immediately. An unknown operand
           ;; forks off a NIL exit while its true path keeps evaluating.
           (let ((exits nil) (result :non-nil))
             (dolist (arg args)
               (case (visit arg frames caller)
                 ((nil) (setf result nil) (return))
                 (:unknown
                  (let* ((name (name-of arg))
                         (cell (and name (resolve-dynamic-cell name frames namespace))))
                    (when cell (store-result cell nil))
                    (setf exits (merge-branch exits namespace frames nil))
                    (when cell (store-result cell :non-nil))))))
             (when exits
               (merge-branch exits namespace frames result)
               (setf namespace (restore-branch exits)
                     result (branch-state-result exits)))
             result))
         (conditional (clauses fallback frames caller)
           ;; IF supplies one clause and an optional fallback. COND
           ;; continues on the false path only, including test effects.
           (let ((exits nil))
             (dolist (clause clauses)
               (unless clause
                 (return-from conditional (invalidate frames)))
               (let ((test (visit (first clause) frames caller)))
                 (when test
                   (let* ((pending (when (eq test :unknown)
                                     (save-branch namespace frames nil)))
                          ;; A bare dynamic variable is non-NIL on entry
                          ;; to its arm and NIL on the fall-through path.
                          (name (and pending (name-of (first clause))))
                          (cell (and name (resolve-dynamic-cell name frames namespace))))
                     (when cell (store-result cell :non-nil))
                     (let ((result (cond ((rest clause)
                                          (sequence-of (rest clause) frames caller))
                                         (pending :non-nil)
                                         (t test))))
                       (when (and (null pending) (null exits))
                         (return-from conditional result))
                       (setf exits (merge-branch exits namespace frames result)))
                     (unless pending
                       (setf namespace (restore-branch exits))
                       (return-from conditional (branch-state-result exits)))
                     (setf namespace (restore-branch pending))
                     (when cell (store-result cell nil))))))
             (let ((result (sequence-of fallback frames caller)))
               (unless exits (return-from conditional result))
               (merge-branch exits namespace frames result)
               (setf namespace (restore-branch exits))
               (branch-state-result exits))))
         (refine-test (name frames value)
           (when name
             (let ((cell (resolve-dynamic-cell name frames namespace)))
               (if cell
                   (store-result cell value)
                   (setf (gethash name namespace)
                         (make-abstract-cell :value value :value-known-p t))))))
         (loop-paths (form frames body-step &key count test test-name varying-elements)
           ;; A missing count admits zero or more iterations. Each failed
           ;; WHILE test contributes its post-test state to the exits.
           (let ((exits nil) (result nil))
             (loop for index from 0
                   do (when (and count (= index count))
                        (return-from loop-paths result))
                      (let* ((snapshot (unless (or varying-elements (and count (<= count 64)))
                                         (save-branch namespace frames result)))
                             (condition (cond (test (funcall test))
                                              (count t)
                                              (t :unknown))))
                        (when (or (null condition) (eq condition :unknown))
                          (when (eq condition :unknown) (refine-test test-name frames nil))
                          (setf exits (merge-branch exits namespace frames result))
                          (unless condition (return))
                          (refine-test test-name frames :non-nil))
                        (when (and (not varying-elements) (>= index 64))
                          (setf (analysis-incomplete-p analysis) t)
                          (add-finding analysis "ALV-INPUT" "Loop analysis limit reached"
                                       :span (object-span form))
                          (return-from loop-paths (invalidate frames)))
                        (setf result (funcall body-step))
                        ;; The true refinement applies to this iteration.
                        ;; Reconsider an unknown guard on the back edge,
                        ;; retaining concrete body writes such as NIL.
                        (when (and test-name (eq condition :unknown))
                          (let ((cell (resolve-dynamic-cell test-name frames namespace
                                                            :complete-chain-p t)))
                            (when (eq (cell-result cell) :non-nil)
                              (store-result cell :unknown))))
                        (when (and snapshot (same-loop-state-p snapshot namespace result))
                          ;; Another visit would have the same test and body.
                          (cond (count (return-from loop-paths result))
                                (exits (return))
                                (t (return-from loop-paths (invalidate frames)))))))
             (setf namespace (restore-branch exits))
             (branch-state-result exits)))
         (while-loop (form args frames caller)
           (unless args (return-from while-loop (invalidate frames)))
           (let* ((test (first args))
                  (name (name-of test)))
             (loop-paths form frames
                         (lambda () (sequence-of (rest args) frames caller))
                         :test (lambda () (visit test frames caller))
                         :test-name name)))
         (repeat-loop (form args frames caller)
           (unless args (return-from repeat-loop (invalidate frames)))
           (let* ((value (visit (first args) frames caller))
                  (count (when (typep value 'clautolisp.autolisp-reader:integer-object)
                           (clautolisp.autolisp-reader:integer-object-value value))))
             (cond
               ((and count (<= count 0)) nil)
               ((or count (member value '(:unknown :non-nil)))
                (loop-paths form frames (lambda () (sequence-of (rest args) frames caller))
                            :count count))
               (t (invalidate frames)))))
         (foreach-loop (form args frames caller)
           (let* ((symbol (first args)) (name (name-of symbol))
                  (body (cddr args)))
             (unless (and name (second args))
               (return-from foreach-loop (invalidate frames)))
             ;; The sequence expression sees the outer binding. The new
             ;; frame is visible only to the loop body and its callees.
             (let* ((value (visit (second args) frames caller))
                    (elements (cond ((null value) nil)
                                    ((proper-form-p value) (mapcar #'literal-result (form-items value)))
                                    ((known-list-p value) (known-list-elements value))
                                    ((member value '(:unknown :non-nil)) :unknown)
                                    (t (return-from foreach-loop (invalidate frames)))))
                    (known (not (eq elements :unknown)))
                    (frame (make-invocation-frame))
                    (inner (cons frame frames))
                    (declaration (occurrence-binding (gethash symbol objects)))
                    (cell (make-abstract-cell :declaration declaration)))
               (when (null elements) (return-from foreach-loop nil))
               (unless body
                 (return-from foreach-loop
                   (case (clautolisp.autolisp-reader:autolisp-dialect-template-name
                          (analysis-dialect analysis))
                     ((:lax :bricscad-v26) value)
                     (otherwise nil))))
               (setf (gethash name (invocation-frame-cells frame)) cell)
               (loop-paths form inner
                           (lambda ()
                             (store-result cell (if known (pop elements) :unknown))
                             (lookup symbol inner caller)
                             (sequence-of body inner caller))
                           :count (and known (length elements))
                           :varying-elements known))))
         (visit (form frames caller)
           (when (minusp (decf remaining))
             (setf (analysis-incomplete-p analysis) t)
             (add-finding analysis "ALV-INPUT" "Direct call analysis limit reached"
                          :span (object-span form))
             (return-from resolve-calls nil))
           (cond
             ((or (named-p form "T") (named-p form "NIL")) (literal-result form))
             ((name-of form)
              (let ((use (lookup form frames caller)))
                (cell-result (and use (resolution-cell use)))))
             ((typep form 'clautolisp.autolisp-reader:quote-object)
              (literal-result (clautolisp.autolisp-reader:quote-object-object form)))
             ((proper-form-p form)
              (let* ((items (form-items form)) (head (first items)) (args (rest items))
                     (definition (gethash form objects)))
                (cond
                  ((null items) nil)
                  ((null (name-of head))
                   (let ((d (gethash head objects)))
                     (if (and (definition-p d) (eq :lambda (definition-kind d)))
                         (direct-call form (first (form-items head)) args frames caller d)
                         (invalidate frames))))
                  ((gethash head objects) (direct-call form head args frames caller))
                  ;; A caller may also shadow a presumed core operator.
                  ((or (gethash (name-of head) namespace)
                       (resolve-dynamic-cell (name-of head) frames namespace))
                   (invalidate frames))
                  ((and (named-p head "FUNCTION") (= 1 (length args)))
                   (literal-result (first args)))
                  ((named-p head "QUOTE") (literal-result (first args)))
                  ((named-p head "IF")
                   (conditional (list (list (first args) (second args))) (cddr args)
                                frames caller))
                  ((named-p head "AND") (conjunction args frames caller))
                  ((named-p head "OR")
                   ;; Single-test COND clauses have the same evaluation
                   ;; paths. AutoLISP OR returns only T or NIL.
                   (let ((result (conditional (mapcar #'list args) nil frames caller)))
                     (case result ((nil :unknown) result) (otherwise :non-nil))))
                  ((named-p head "COND")
                   (conditional (loop for clause in args
                                      collect (and (proper-form-p clause) (form-items clause)))
                                nil frames caller))
                  ((named-p head "WHILE") (while-loop form args frames caller))
                  ((named-p head "REPEAT") (repeat-loop form args frames caller))
                  ((named-p head "FOREACH") (foreach-loop form args frames caller))
                  ((named-p head "PROGN") (sequence-of args frames caller))
                  ((named-p head "SETQ")
                   (loop for (symbol value) on args by #'cddr
                         for result = (assign symbol value frames caller)
                         finally (return result)))
                  ((and definition (eq :lambda (definition-kind definition))) definition)
                  ((and definition (member (definition-kind definition) '(:defun :defun-q)))
                   (let ((name (definition-name definition)))
                     (multiple-value-bind (cell origin)
                         (resolve-dynamic-cell name frames namespace :complete-chain-p t)
                       (when (and (eq origin :namespace)
                                  (getf (analysis-migration analysis) :forbid-redefinition)
                                  (definition-p (cell-result cell))
                                  (not (gethash form reported)))
                         (setf (gethash form reported) '(:redefinition))
                         (add-finding analysis "ALV-BIND-008"
                                      (format nil "Replacing global function ~A" name)
                                      :span (object-span (first args)) :severity :warning))
                       (if (eq origin :frame)
                           (store-result cell definition)
                           (setf (gethash name namespace)
                                 (make-abstract-cell :value definition :value-known-p t)))))
                   :unknown)
                  (t (invalidate frames)))))
             ((typep form 'clautolisp.autolisp-reader:cons-object) (invalidate frames))
             (t form))))
      (unless (or (analysis-incomplete-p analysis) (find :error (analysis-diagnostics analysis) :key #'finding-severity))
        (dolist (forms (reverse (analysis-unit-forms analysis)))
          (setf (analysis-last-value analysis) (sequence-of forms nil nil)))
        (let* ((entries (advanced-option analysis :entry-points))
               (roots (loop for name in entries when (stringp name) collect (string-upcase name))))
          ;; Freeze the list before visiting any command. The source order
          ;; of declarations and the hash iteration order are independent.
          (when (member :commands entries)
            (let ((commands
                    (loop for name being the hash-keys of namespace using (hash-value cell)
                          for target = (cell-result cell)
                          when (and (uiop:string-prefix-p "C:" name) (> (length name) 2)
                                    (definition-p target) (eql 0 (definition-arity target))
                                    (not (member name roots :test #'equal)))
                            collect name)))
              (setf roots (append roots (sort commands #'string<)))))
          (dolist (name roots) (visit-entry name)))))
    (when uncertain
      (coverage-gap analysis
                    (format nil "Bindings uncertain after opaque effects: ~{~A~^, ~}"
                            (sort uncertain #'string<))))
    (when (getf (analysis-migration analysis) :portability)
      (check-command-names analysis commands))
    (when (member :migration (analysis-migration analysis))
      (check-command-migrations analysis commands))
    analysis))

(defun complete-index (analysis check-calls &optional load-reader load-files)
  (cond ((not check-calls) (coverage-gap analysis "Call analysis not requested"))
        ((analysis-incomplete-p analysis) (coverage-gap analysis "Input incomplete"))
        ((find :error (analysis-diagnostics analysis) :key #'finding-severity)
         (setf (analysis-calls-blocked-p analysis) t))
        (t
         (resolve-calls analysis load-reader load-files)
         (let ((reached (make-hash-table :test 'eq)))
           (dolist (use (analysis-resolutions analysis))
             (setf (gethash (resolution-target use) reached) t))
           (dolist (definition (analysis-definitions analysis))
             (unless (or (gethash definition reached) (gethash definition (analysis-summaries analysis))
                         (member definition (analysis-replaced analysis)))
               (coverage-gap analysis "Function body without an invocation context"))))))
  (when check-calls (build-flow analysis) (summarize-program analysis))
  (when (analysis-advanced analysis) (advanced-checks analysis) (measure-program analysis) (run-checks analysis))
  (setf (analysis-gaps analysis) (nreverse (analysis-gaps analysis)))
  (setf (analysis-resolutions analysis) (nreverse (analysis-resolutions analysis))
        (analysis-unit-forms analysis) nil
        (analysis-load-forms analysis) nil
        (analysis-indexed-objects analysis) nil)
  (dolist (definition (analysis-definitions analysis))
    (setf (definition-body definition) nil))
  (finish-analysis analysis))
