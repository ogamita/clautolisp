(in-package #:clautolisp.alv)

(defun index-forms (analysis forms &aux iteration-bindings)
  ;; This is a syntactic index, NOT a proof of reachability or liveness.
  ;; Function bodies receive a fresh invocation declaration set. No lexical
  ;; outer environment is captured. Free names may resolve in a caller.
  (labels
      ((issue (id message object certain)
         (when certain
           (add-finding analysis id message :span (object-span object))))
       (reference (object kind owner certain)
         (let* ((name (name-of object))
                (binding (or (find name iteration-bindings :key #'binding-name :test #'equal)
                             (and owner name
                                  (find name (definition-bindings owner)
                                        :key #'binding-name :test #'string=)))))
           (when name
             (when (member kind '(:write :definition-write))
               (setf (gethash name (analysis-possible-writes analysis)) t))
             (let ((occurrence
                     (make-occurrence
                      :name name :kind kind :span (object-span object)
                      :owner owner :binding binding
                      :symbol-record (symbol-identity analysis name)
                      :certainty (if certain :known-syntax-context :unknown-syntax-context)
                      :resolution (cond (binding :current-frame-candidate)
                                        (owner :dynamic-or-global)
                                        (t :namespace-candidate)))))
               (setf (gethash object (analysis-indexed-objects analysis)) occurrence)
               (push occurrence (analysis-occurrences analysis))))))
       (core-head-p (object expected owner)
         ;; A visible declaration or a previously indexed possible write
         ;; is enough to withhold the built-in syntax assumption. Absence
         ;; of those facts is not proof of unmodified runtime state.
         (and (named-p object expected)
              (let ((name (name-of object)))
                (not (or (find name iteration-bindings :key #'binding-name :test #'equal)
                         (gethash name (analysis-possible-writes analysis))
                         (and owner
                              (find name (definition-bindings owner)
                                    :key #'binding-name :test #'string=)))))))
       (declare-frame (params definition certain)
         ;; Preserve duplicate names as one binding (first declaration); do
         ;; not import CL lambda-list syntax. &rest is dialect-dependent.
         (cond
           ((or (proper-form-p params) (named-p params "NIL"))
            (let ((kind :parameter) (rest-p nil) (rest-seen nil) (slash-seen nil))
              (dolist (param (if (proper-form-p params) (form-items params) nil))
                (cond
                  ((named-p param "/")
                   (when (or slash-seen rest-p)
                     (issue "ALV-SYN-102" "Misplaced slash in parameter list" param certain))
                   (setf kind :local slash-seen t rest-p nil))
                  ((named-p param "&REST")
                   (when (and certain (not rest-seen))
                     (let ((dialect (analysis-dialect analysis)))
                       (when (or (eq :strict (clautolisp.autolisp-reader:autolisp-dialect-name dialect))
                                 (eq :autocad (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
                         (add-finding analysis "ALV-DIA-103" "&REST requires a variadic dialect"
                                      :span (object-span param)
                                      :severity (if (eq :autocad (clautolisp.autolisp-reader:autolisp-dialect-product dialect))
                                                    :warning :error)))))
                   (when (or slash-seen rest-seen)
                     (issue "ALV-SYN-002" "Misplaced rest parameter marker" param certain))
                   (setf rest-seen t rest-p t))
                  ((name-of param)
                   (when (and rest-seen (not rest-p) (not slash-seen))
                     (issue "ALV-SYN-002" "Only one name may follow &REST" param certain))
                   (if (find (name-of param) (definition-bindings definition)
                             :key #'binding-name :test #'string=)
                       (when certain
                         (add-finding analysis "ALV-SYN-103" "Duplicate parameter or local"
                                      :span (object-span param) :severity :warning))
                     (push (make-binding :name (name-of param)
                                         :kind (if rest-p :rest kind)
                                         :span (object-span param)
                                         :owner definition
                                         :symbol-record (symbol-identity analysis (name-of param)))
                           (definition-bindings definition)))
                   (setf rest-p nil))
                  (t (issue "ALV-SYN-104" "Non-symbol parameter" param certain))))
              (when rest-p
                (issue "ALV-SYN-002" "Missing rest parameter" params certain))
              (setf (definition-bindings definition)
                    (nreverse (definition-bindings definition)))))
           (t (issue "ALV-SYN-002" "Expected AutoLISP parameter list" params certain))))
       (function-form (form args owner certain kind named)
         (let* ((name (and named (first args)))
                (params (if named (second args) (first args)))
                (body (if named (cddr args) (rest args))))
           (cond
             ((or (null params) (and named (null (name-of name))))
              (issue "ALV-SYN-002" "Missing function name or parameter list" form certain))
             (t
              (let ((definition
                      (make-definition :id (incf (analysis-next-definition-id analysis))
                                       :name (and named (name-of name))
                                       :kind kind :span (object-span form)
                                       :certainty (if certain :known-syntax-context
                                                      :unknown-syntax-context))))
                (when named (reference name :definition-write owner certain))
                (declare-frame params definition certain)
                (setf (gethash form (analysis-indexed-objects analysis)) definition
                      (definition-body definition) body)
                (when (eq kind :defun-q)
                  (setf (definition-list-body definition)
                        (clautolisp.autolisp-reader.internal:make-cons-object
                         :elements (cons params body) :span (object-span form))))
                ;; Duplicate or malformed declarations lose information in
                ;; the binding index. Only an exact fixed list proves arity.
                (when (and (member kind '(:defun :defun-q :lambda)) (proper-form-p params))
                  (let* ((items (form-items params))
                         (slash (position-if (lambda (item) (named-p item "/")) items))
                         (marker (position-if (lambda (item) (named-p item "&REST")) items)))
                    (when (and (= (length items)
                                  (+ (length (definition-bindings definition))
                                     (if slash 1 0) (if marker 1 0)))
                               (or (null marker) (= (+ marker 2) (or slash (length items)))))
                      (setf (definition-arity definition)
                            (if marker (list :minimum marker) (or slash (length items)))))))
                (push definition (analysis-definitions analysis))
                (let ((outer iteration-bindings))
                  (setf iteration-bindings nil)
                  (walk-many body definition certain)
                  (setf iteration-bindings outer)))))))
       (foreach-form (args owner certain)
         (let* ((symbol (first args)) (name (name-of symbol)))
           (when (and symbol (null name))
             (issue "ALV-SYN-104" "FOREACH binding must be a symbol" symbol certain))
           (when (second args) (walk (second args) owner certain))
           (when name
             (push (make-binding :name name :kind :iteration :span (object-span symbol)
                                 :owner owner :symbol-record (symbol-identity analysis name))
                   iteration-bindings)
             (reference symbol :iteration-binding owner certain)
             (walk-many (cddr args) owner certain)
             (pop iteration-bindings))))
       (walk-many (forms owner certain)
         (dolist (form forms) (walk form owner certain)))
       (walk (form owner certain)
         (cond
           ((typep form 'clautolisp.autolisp-reader:quote-object) nil)
           ((name-of form)
            (unless (or (named-p form "NIL") (named-p form "T"))
              (reference form :read owner certain)))
           ((and (typep form 'clautolisp.autolisp-reader:cons-object)
                 (not (proper-form-p form)))
            (issue "ALV-SYN-101" "Improper application argument list" form certain))
           ((proper-form-p form)
            (let* ((items (form-items form)) (head (first items)) (args (rest items)))
              (cond
                ((null items) nil)
                ((typep head '(or clautolisp.autolisp-reader:integer-object
                                  clautolisp.autolisp-reader:real-object))
                 (issue "ALV-SYN-001" "Numeric literal in operator position" head certain))
                ((core-head-p head "QUOTE" owner)
                 (unless (= 1 (length args))
                   (issue "ALV-SYN-003" "QUOTE requires one operand" form certain)))
                ((core-head-p head "DEFUN" owner)
                 (function-form form args owner certain :defun t))
                ((core-head-p head "DEFUN-Q" owner)
                 (function-form form args owner certain :defun-q t))
                ((core-head-p head "LAMBDA" owner)
                 (function-form form args owner certain :lambda nil))
                ((core-head-p head "SETQ" owner)
                 (unless (and args (evenp (length args)))
                   (issue (if args "ALV-SYN-106" "ALV-SYN-003") "SETQ requires symbol/value pairs" form certain))
                 (loop for (target value) on args by #'cddr
                       do (when value (walk value owner certain))
                          (if (name-of target)
                              (reference target :write owner certain)
                              (issue "ALV-SYN-004" "SETQ target is not a symbol" target certain))))
                ((core-head-p head "IF" owner)
                 (unless (<= 2 (length args) 3)
                   (issue "ALV-SYN-003" "IF requires two or three operands" form certain))
                 (walk-many args owner certain))
                ((or (core-head-p head "WHILE" owner) (core-head-p head "REPEAT" owner))
                 (unless args
                   (issue "ALV-SYN-003" (format nil "~A requires at least one operand"
                                                (name-of head)) form certain))
                 (walk-many args owner certain))
                ((some (lambda (name) (core-head-p head name owner))
                       '("PROGN" "AND" "OR"))
                 (walk-many args owner certain))
                ((core-head-p head "COND" owner)
                 (dolist (clause args)
                   (if (and (proper-form-p clause) (form-items clause))
                       (walk-many (form-items clause) owner certain)
                       (issue "ALV-SYN-107" "Expected nonempty COND clause" clause certain))))
                ((core-head-p head "FOREACH" owner)
                 (unless (second args)
                   (issue "ALV-SYN-003" "FOREACH requires a name and a list" form certain))
                 (foreach-form args owner certain))
                ((core-head-p head "VLAX-FOR" owner)
                 (when (name-of (first args)) (reference (first args) :write owner certain))
                 (walk-many (rest args) owner certain))
                ((some (lambda (name) (core-head-p head name owner))
                       '("TRACE" "UNTRACE" "FUNCTION"))
                 ;; Designators are not ordinary value reads.
                 (dolist (argument args)
                   (when (name-of argument) (reference argument :designator owner certain))))
                ((name-of head)
                 (when (and (getf (analysis-migration analysis) :portability)
                            (member (name-of head) '("COMMAND" "COMMAND-S" "VL-CMDF") :test #'equal))
                   (push form (analysis-command-sites analysis)))
                 (reference head :call owner certain)
                 ;; The recursive effect walk has no evaluated operands.
                 ;; Retain only a literal, unshadowed FUNCTION designator.
                 (when (and (named-p head "APPLY") (= (length args) 2)
                            (proper-form-p (first args)))
                   (let ((parts (form-items (first args))))
                     (when (and (= 2 (length parts)) (core-head-p (first parts) "FUNCTION" owner)
                                (name-of (second parts))
                                (core-head-p (second parts) (name-of (second parts)) owner))
                       (setf (occurrence-apply-name (gethash head (analysis-indexed-objects analysis)))
                             (name-of (second parts))))))
                 ;; Unknown target may be a special form/macro. Index
                 ;; syntactic candidates, never confirm diagnostics here.
                 (walk-many args owner nil))
                (t
                 ;; Give an immediate lambda invocation its own call site.
                 (walk head owner nil)
                 (let ((d (gethash head (analysis-indexed-objects analysis))))
                   (when (and (definition-p d) (eq :lambda (definition-kind d)))
                     (reference (first (form-items head)) :call owner certain)))
                 (walk-many args owner nil))))))))
    (walk-many forms nil t))
  (push forms (analysis-unit-forms analysis))
  analysis)
