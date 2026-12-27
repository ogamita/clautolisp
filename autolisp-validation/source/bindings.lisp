(in-package #:clautolisp.alv)

;; Abstract binding state shared by future CFG/call-graph analysis. This does
;; not evaluate AutoLISP, call host functions, or choose target call dispatch.
;; Frames are ordered innermost first and belong to hypothetical invocations.
(defstruct abstract-cell declaration value (value-known-p nil))
(defstruct invocation-frame definition arguments
  (cells (make-hash-table :test 'equal)))

(defun make-frame-for-definition (definition)
  (let ((frame (make-invocation-frame :definition definition)))
    (dolist (declaration (definition-bindings definition))
      (setf (gethash (binding-name declaration) (invocation-frame-cells frame))
            (make-abstract-cell :declaration declaration
                                :value nil
                                :value-known-p (eq :local (binding-kind declaration)))))
    frame))

(defun resolve-dynamic-cell (name frames namespace
                             &key complete-chain-p complete-namespace-p)
  "Lookup one name for ALL roles. FRAMES are a known contiguous innermost
prefix of the dynamic chain, NAMESPACE an explicit table of outer cells.
Return CELL and :FRAME, :NAMESPACE, :UNKNOWN or :ABSENT. An unknown
intervening caller may shadow the namespace. Absence is established only
in a closed world. :ABSENT is provenance, not an observable unbound
value: a read projects it to the same AutoLISP NIL as a known NIL cell.
Retain the frame even when its cell value is NIL: otherwise the outer
value would incorrectly become visible. CALL dispatch through a formal or local is a separate target contract."
  (dolist (frame frames)
    (multiple-value-bind (cell present-p)
        (gethash name (invocation-frame-cells frame))
      (when present-p
        (return-from resolve-dynamic-cell (values cell :frame)))))
  (unless complete-chain-p
    (return-from resolve-dynamic-cell (values nil :unknown)))
  (multiple-value-bind (cell present-p) (gethash name namespace)
    (cond (present-p (values cell :namespace))
          (complete-namespace-p (values nil :absent))
          (t (values nil :unknown)))))

(defun read-dynamic-value (name frames namespace
                           &key complete-chain-p complete-namespace-p)
  "Return abstract VALUE, KNOWN-P and internal ORIGIN. For a known absent
binding return NIL, T, :ABSENT: ordinary AutoLISP reads do not distinguish
this from a present NIL cell. An unknown caller or namespace is not NIL.
The third value is analysis provenance, not an AutoLISP observable."
  (multiple-value-bind (cell origin)
      (resolve-dynamic-cell name frames namespace
                            :complete-chain-p complete-chain-p
                            :complete-namespace-p complete-namespace-p)
    (cond (cell (let ((known-p (abstract-cell-value-known-p cell)))
                  (values (and known-p (abstract-cell-value cell))
                          known-p origin)))
          ((eq origin :absent) (values nil t origin))
          (t (values nil nil origin)))))

(defun write-abstract-cell-value (cell value &key (known-p t))
  "Update an already resolved storage cell. NIL clears the language-level
value but must not remove the dynamic declaration or expose an outer cell."
  (setf (abstract-cell-value cell) (and known-p value)
        (abstract-cell-value-known-p cell) known-p)
  cell)

(defun abstract-boundp-result (name frames namespace
                              &key complete-chain-p complete-namespace-p)
  "Pure projection of BOUNDP's result for a resolved symbol designator
(canonical name string), or the distinguished NIL object. Return VALUE
and KNOWN-P. Do not equate BOUNDP to symbol-table presence or a prior
assignment test. Its documented name-creation side effect is separate
and is not executed by this projection."
  (if (or (null name) (string-equal name "NIL"))
      (values nil t)
      (multiple-value-bind (value known-p)
          (read-dynamic-value name frames namespace
                              :complete-chain-p complete-chain-p
                              :complete-namespace-p complete-namespace-p)
        (values (and known-p (not (null value))) known-p))))
