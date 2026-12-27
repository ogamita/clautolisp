(in-package #:clautolisp.alv)

;; Abstract binding state shared by future CFG/call-graph analysis. This does
;; not evaluate AutoLISP, call host functions, or choose target call dispatch.
;; Frames are ordered innermost first and belong to hypothetical invocations.
(defstruct abstract-cell declaration value (value-known-p nil))
(defstruct invocation-frame definition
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
in a closed world; a known NIL cell is distinct from an absent binding.
CALL dispatch through a formal or local is a separate target contract."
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
