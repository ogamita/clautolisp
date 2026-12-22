;;;; probes/sources/probe-dimspace.lsp
;;;;
;;;; DIMSPACE's effect on a stack of parallel linear dimensions, to pin the vendor
;;;; geometry cador's (future) DIMSPACE must match (see
;;;; deferred-dim-star-mutation-commands, the geometry batch). DIMSPACE adjusts the
;;;; spacing between the dimension LINES of several parallel dimensions that share a
;;;; common extension origin: select a base dimension (its line stays), select the
;;;; dimensions to space, then enter a value -- or Auto (the default), or 0 to align
;;;; them all onto the base's dimension line.
;;;;
;;;; We author three horizontal DIMLINEARs over the SAME X extent (0,0)->(10,0) at
;;;; UNEQUAL dimension-line heights (y = 3, 6, 10), then run DIMSPACE and read back
;;;; each dimension's group-10 Y (the dimension-line offset -- for a horizontal
;;;; linear dimension the definition point lies on the dimension line, so its Y is
;;;; the line's height; the X may be the 2nd extension point or the midpoint
;;;; depending on vendor, but the Y is what spacing moves).
;;;;
;;;; What we want to learn:
;;;;   - value 2: do the spaced dimensions land at base.y +/- 2, +/- 4, ...?
;;;;   - value 0: are they all aligned onto the base dimension line (same Y)?
;;;;   - Auto (default): what gap does AutoCAD choose (the documented rule is twice
;;;;     the dimension text height, i.e. 2*DIMTXT*DIMSCALE = 2*0.18 = 0.36 by
;;;;     default)?
;;;;   - which dimension is treated as the base / anchor, and the ordering of the
;;;;     others (by current distance from the base?).
;;;;
;;;; (entget) is the instrument (the APP form), which is what cador must match. The
;;;; (ename ...) selections need no on-screen pick (headless accoreconsole has no
;;;; viewport): DIMSPACE takes the base and the set as enames and a value token.

;; the Y of a dimension's group-10 definition point as a parseable token.
(defun space--y (dim / ed v)
  (if (and dim (= (type dim) 'ENAME))
    (progn
      (setq ed (entget dim))
      (setq v (cdr (assoc 10 ed)))
      (if (listp v) (rtos (cadr v) 2 3) "nil"))
    "nil"))

;; author three stacked horizontal DIMLINEARs at y = 3, 6, 10 over the same extent,
;; return the list (d1 d2 d3) of their enames (d1 the lowest), or nil on failure.
(defun space--stack (/ before d1 d2 d3)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "0,3"))) '())
  (setq d1 (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "0,6"))) '())
  (setq d2 (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "0,10"))) '())
  (setq d3 (entlast))
  (if (and d1 d2 d3 (not (eq d1 before)) (not (eq d2 d1)) (not (eq d3 d2)))
    (list d1 d2 d3)))

;; erase everything created after BEFORE (the entlast before authoring).
(defun space--erase (before / e nxt)
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq nxt (entnext e))
    (vl-catch-all-apply (function (lambda () (entdel e))) '())
    (setq e nxt)))

;; author the stack, run DIMSPACE with base d1 spacing d2 + d3 by VALUE (a token:
;; a number string, "0", or "_Auto"), read back the three Y offsets, erase, report.
(defun space--author (value / before stack d1 d2 d3 row)
  (setq before (entlast))
  (setq stack (space--stack))
  (if stack
    (progn
      (setq d1 (car stack) d2 (cadr stack) d3 (caddr stack))
      (vl-catch-all-apply
        (function (lambda ()
          (command "_.DIMSPACE" d1 d2 d3 "" value))) '())
      (command)
      (setq row (strcat "d1.y=" (space--y d1)
                        " d2.y=" (space--y d2)
                        " d3.y=" (space--y d3))))
    (setq row "(no-stack)"))
  (space--erase before)
  row)

(defun cad-probe-run-dimspace-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  (cad-probe-capture "dimspace" "DIMSPACE value 2 -> equal spacing of 2 from the base line"
    (function (lambda () (space--author "2"))))
  (cad-probe-capture "dimspace" "DIMSPACE value 0 -> all lines aligned onto the base"
    (function (lambda () (space--author "0"))))
  (cad-probe-capture "dimspace" "DIMSPACE Auto -> the automatic gap (2*DIMTXT?)"
    (function (lambda () (space--author "_Auto"))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
