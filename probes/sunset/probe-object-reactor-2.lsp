;;;; probe-object-reactor-2.lsp -- deferred-object-reactor-owner, part 2 of 3: an
;;;; object reactor in a GUI CAD. Each part is LOADed by its own script line, so
;;;; part 2 and 3 run in later Lisp calls (a notification left pending would show
;;;; there). GUI AutoCAD 2022 and BricsCAD V25.2, 2026-12-20; results/.
;; Object reactors, part 2: a later Lisp call.
(setq g-f (open okw-result-file "a"))
(defun g-out (name val) (prin1 (list name val) g-f) (write-line "" g-f))
(g-out "pending-after-part1" (reverse or-log))
(setq or-log nil)
(entmod (subst (cons 62 3) (assoc 62 (entget (vlax-vla-object->ename or-e1))) (entget (vlax-vla-object->ename or-e1))))
(g-out "after-entmod-e1" (reverse or-log))
(setq or-log nil)
(command "_CHPROP" (vlax-vla-object->ename or-e1) "" "_C" "4" "")
(g-out "after-chprop-e1" (reverse or-log))
(setq or-log nil)
(vlr-owner-add or-r3 or-e2)
(vla-put-color or-e2 5)
(g-out "after-owner-add-e2" (list (length (vlr-owners or-r3)) (reverse or-log)))
(setq or-log nil)


(close g-f)
(princ)
