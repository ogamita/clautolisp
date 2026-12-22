;;;; probes/sources/probe-div-zero.lsp
;;;;
;;;; B13 -- divide-by-zero & abort hazards (autolisp-spec ch.8 arithmetic).
;;;; QUARANTINED (manifest flag `quarantine'): on BricsCAD V26 a real
;;;; divide-by-zero ABORTS the application uncatchably (the spec harvest
;;;; records this -- see probe-numeric-edges.lsp's header), which would take
;;;; the whole run down with it. So this suite is NEVER part of a default
;;;; run; it runs only when PROBE_SUITES names it, ALONE, with a low timeout,
;;;; and any-result-is-success (exactly as probe-load-refusal.lsp is run).
;;;;
;;;; The three outcomes to distinguish, per vendor and per operand type:
;;;;   - trappable ERROR (vl-catch-all-apply catches it -> status "error"),
;;;;   - a VALUE (status "ok" with the number -- e.g. a signed infinity or 0),
;;;;   - a HARD ABORT (uncatchable; the run stops and later cases are MISSING,
;;;;     which is itself the measurement -- the run-start is written first so
;;;;     even a truncated run keeps its provenance).
;;;; AutoCAD is the open half; BricsCAD's abort is already on record.
;;;;
;;;; Portability (probes/README.org): each form is held as a STRING and
;;;; (eval (read ...))'d under vl-catch-all-apply, so a trappable error fails
;;;; THAT case only; the case name is the exact expression, re-evaluable.

(defun cad-probe--dz (case-text)
  (cad-probe-capture "div-zero" case-text
    (function (lambda () (vl-prin1-to-string (eval (read case-text)))))))

(defun cad-probe-run-div-zero-probes ()
  (cad-probe-note "div-zero" "hazard"
    "integer vs real divide-by-zero and rem: trappable error / value / hard abort")
  ;; integer / integer 0
  (cad-probe--dz "(/ 1 0)")
  (cad-probe--dz "(/ 0 0)")
  (cad-probe--dz "(/ -1 0)")
  ;; real operands
  (cad-probe--dz "(/ 1.0 0.0)")
  (cad-probe--dz "(/ 0.0 0.0)")
  (cad-probe--dz "(/ -1.0 0.0)")
  ;; mixed int / real
  (cad-probe--dz "(/ 1 0.0)")
  (cad-probe--dz "(/ 1.0 0)")
  ;; multi-argument: a later zero divisor
  (cad-probe--dz "(/ 10 2 0)")
  (cad-probe--dz "(/ 10.0 2.0 0.0)")
  ;; remainder / modulo by zero
  (cad-probe--dz "(rem 1 0)")
  (cad-probe--dz "(rem 1.0 0.0)")
  (princ))
