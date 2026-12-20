;;;; probe-object-reactor-1.lsp -- deferred-object-reactor-owner, part 1 of 3: an
;;;; object reactor in a GUI CAD. Each part is LOADed by its own script line, so
;;;; part 2 and 3 run in later Lisp calls (a notification left pending would show
;;;; there). GUI AutoCAD 2022 and BricsCAD V25.2, 2026-12-20; results/.
;; Object reactors, part 1: set up, modify (results read in part 2, a later Lisp call).
(vl-load-com)
(setq g-f (open okw-result-file "w"))
(defun g-out (name val) (prin1 (list name val) g-f) (write-line "" g-f))
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (setq or-e1 (vlax-ename->vla-object (entlast)))
(entmake '((0 . "LINE") (10 5.0 0.0 0.0) (11 6.0 1.0 0.0))) (setq or-e2 (vlax-ename->vla-object (entlast)))
(defun or-cb3 (owner reactor args)
  (setq or-log (cons (list 'cb3 (vlr-current-reaction-name) (type owner) (cond ((equal owner or-e1) 'e1) ((equal owner or-e2) 'e2) (t owner)) (type reactor) args) or-log)))
(defun or-cb2 (reactor args)
  (setq or-log (cons (list 'cb2 (vlr-current-reaction-name) (type reactor) args) or-log)))
(setq or-log nil)
(setq or-r3 (vlr-object-reactor (list or-e1) "d3" '((:vlr-modified . or-cb3))))
(setq or-r2 (vlr-object-reactor (list or-e1) "d2" '((:vlr-modified . or-cb2))))
(g-out "owners" (list (length (vlr-owners or-r3)) (equal (car (vlr-owners or-r3)) or-e1)))
(vla-put-color or-e1 1)
(g-out "after-put-color-e1-same-call" (reverse or-log))
(setq or-log nil)
(vla-put-color or-e2 2)
(g-out "after-put-color-e2-same-call" (reverse or-log))
(setq or-log nil)
(close g-f)
(princ)
