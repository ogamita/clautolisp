(in-package #:clautolisp.alv)

;; Explicit, inert model. A BINDING identifies one declaration, not a CL
;; symbol cell. References all share the same name space, regardless of use.
(defstruct symbol-record name)
(defstruct binding name kind span owner symbol-record)
(defstruct definition id name kind span bindings certainty arity body list-body)
(defstruct occurrence name apply-name kind span owner binding symbol-record resolution certainty)
(defstruct resolution occurrence cell origin caller target candidates load-effects)
(defstruct finding id suggestions fingerprint baseline waivers severity message span path reader-code byte-start byte-end)
(defstruct analysis dialect command-sites migration advanced cache metrics dependencies units project runtime-inputs flow last-value replaced comments audit (summaries (make-hash-table)) code-origins globals require-declarations disabled gaps calls-blocked-p
  (byte-maps (make-hash-table :test 'equal))
  (unit-forms nil) (load-forms nil) (resolutions nil) (indexed-objects (make-hash-table :test 'eq))
  (diagnostics '()) (definitions '()) (occurrences '())
  (symbols (make-hash-table :test 'equal))
  (possible-writes (make-hash-table :test 'equal)) (next-definition-id 0)
  (incomplete-p nil))

(defun coverage-gap (analysis reason)
  (pushnew reason (analysis-gaps analysis) :test #'equal))

(defun object-span (object)
  (typecase object
    (clautolisp.autolisp-reader:symbol-object
     (clautolisp.autolisp-reader:symbol-object-span object))
    (clautolisp.autolisp-reader:cons-object
     (clautolisp.autolisp-reader:cons-object-span object))
    (clautolisp.autolisp-reader:quote-object
     (clautolisp.autolisp-reader:quote-object-span object))
    (clautolisp.autolisp-reader:string-object
     (clautolisp.autolisp-reader:string-object-span object))
    (clautolisp.autolisp-reader:integer-object
     (clautolisp.autolisp-reader:integer-object-span object))
    (clautolisp.autolisp-reader:real-object
     (clautolisp.autolisp-reader:real-object-span object))))

(defun raw-symbol-name (object)
  (when (typep object 'clautolisp.autolisp-reader:symbol-object)
    (clautolisp.autolisp-reader:symbol-object-canonical-name object)))

(defun name-of (object)
  ;; The reader may represent the spelling NIL with a symbol-object.
  ;; It denotes the distinguished AutoLISP value, not a bindable name.
  (let ((name (raw-symbol-name object)))
    (unless (and name (string-equal name "NIL")) name)))

(defun named-p (object name)
  (let ((actual (raw-symbol-name object)))
    (and actual (string-equal actual name))))

(defun proper-form-p (object)
  (and (typep object 'clautolisp.autolisp-reader:cons-object)
       (not (clautolisp.autolisp-reader:cons-object-dotted-p object))))

(defun form-items (object)
  (clautolisp.autolisp-reader:cons-object-elements object))

(defun add-finding (analysis id message &key suggestions span path (severity :error) reader-code)
  (push (make-finding :suggestions suggestions :id id :message message :span span :path path
                      :severity severity :reader-code reader-code)
        (analysis-diagnostics analysis)))

(defun finish-analysis (analysis)
  (setf (analysis-diagnostics analysis) (nreverse (analysis-diagnostics analysis))
        (analysis-definitions analysis) (nreverse (analysis-definitions analysis))
        (analysis-occurrences analysis) (nreverse (analysis-occurrences analysis)))
  analysis)

(defun symbol-identity (analysis name)
  ;; Logical source namespace only; document/VLX identity belongs to project
  ;; analysis. This is a name record, never a runtime CL symbol or value cell.
  (or (gethash name (analysis-symbols analysis))
      (setf (gethash name (analysis-symbols analysis))
            (make-symbol-record :name name))))
