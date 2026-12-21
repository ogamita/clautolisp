;;;; probe-object-reactor-3.lsp -- deferred-object-reactor-owner, part 3 of 3: an
;;;; object reactor in a GUI CAD. Each part is LOADed by its own script line, so
;;;; part 2 and 3 run in later Lisp calls (a notification left pending would show
;;;; there). GUI AutoCAD 2022 and BricsCAD V25.2, 2026-12-20; results/.
;; Object reactors, part 3: what part 2 left pending, then clean up.
(setq g-f (open okw-result-file "a"))
(defun g-out (name val) (prin1 (list name val) g-f) (write-line "" g-f))
(g-out "pending-after-part2" (reverse or-log))
(vlr-remove or-r3) (vlr-remove or-r2)
(g-out "DONE" T)
(close g-f)
(princ)
