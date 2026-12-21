;;;; probes/sources/probe-dimtedit.lsp
;;;;
;;;; DIMTEDIT's effect on a dimension's (entget) report, to confirm the
;;;; SPEC-UNCERTAIN entget deltas cador's %move-dimension-text assumes (see
;;;; deferred-dim-star-mutation-commands). DIMTEDIT repositions / justifies an
;;;; existing dimension's measurement text; for each option we author a known
;;;; horizontal DIMLINEAR, apply the option, read back the DIMENSION's group 11
;;;; (text midpoint), group 70 (is the user-placed-text flag bit 128 set?), and the
;;;; text-rotation groups 51 / 53 (which group carries the Angle option, in radians
;;;; or degrees), then erase it.
;;;;
;;;; What we want to learn:
;;;;   - a picked point: does group 11 become that point, and does group 70 gain
;;;;     bit 128 (text at a user-defined location)?
;;;;   - Home: is the flag cleared and the text returned to the centred default?
;;;;   - Left / Right / Center: the group-11 position along the dimension line;
;;;;   - Angle 45: which group holds the text rotation (51 vs 53) and its UNIT
;;;;     (radians ~0.785 vs degrees 45).
;;;;
;;;; (entget) is the instrument (angles in radians, the APP form), which is what
;;;; cador must match -- not the DXF file encoding. Coordinate input and the
;;;; (ename ...) selection need no on-screen pick (headless accoreconsole has no
;;;; viewport): DIMTEDIT takes the dimension as an ename and a point / keyword.

;; one group code's value as a parseable token (point, real, or nil).
(defun tedit--g (ed code / v)
  (setq v (cdr (assoc code ed)))
  (cond
    ((null v) "nil")
    ((listp v) (strcat "(" (rtos (car v) 2 3) " " (rtos (cadr v) 2 3) ")"))
    ((numberp v) (rtos v 2 4))
    (t "?")))

(defun tedit--g70 (ed / v)
  (setq v (cdr (assoc 70 ed)))
  (if v (itoa (fix v)) "nil"))

;; the row read off a dimension after an edit: text midpoint, flag, rotations.
(defun tedit--row (dim / ed)
  (if (and dim (= (type dim) 'ENAME))
    (progn
      (setq ed (entget dim))
      (strcat (cdr (assoc 0 ed))
              " 70=" (tedit--g70 ed)
              " 11=" (tedit--g ed 11)
              " 51=" (tedit--g ed 51)
              " 53=" (tedit--g ed 53)))
    "(no-dim)"))

;; author a horizontal DIMLINEAR, apply OPTS (a list for (command "_.DIMTEDIT" dim
;; . OPTS)), read the dimension's row, erase everything, return the row.
(defun tedit--author (opts / before dim row e nxt)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda ()
    (command "_.DIMLINEAR" "0,0" "10,0" "5,3"))) '())
  (setq dim (entlast))
  (if (and dim (not (eq dim before)))
    (progn
      (vl-catch-all-apply (function (lambda ()
        (apply 'command (append (list "_.DIMTEDIT" dim) opts)))) '())
      (setq row (tedit--row dim)))
    (setq row "(no-dim)"))
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq nxt (entnext e))
    (vl-catch-all-apply (function (lambda () (entdel e))) '())
    (setq e nxt))
  row)

(defun cad-probe-run-dimtedit-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  (cad-probe-capture "dimtedit" "DIMTEDIT picked point (8,8) -> group 11 + flag"
    (function (lambda () (tedit--author (list "8,8")))))
  (cad-probe-capture "dimtedit" "DIMTEDIT Home -> centred default, flag cleared"
    (function (lambda () (tedit--author (list "8,8" "_Home")))))
  (cad-probe-capture "dimtedit" "DIMTEDIT Left -> left end of the dimension line"
    (function (lambda () (tedit--author (list "_Left")))))
  (cad-probe-capture "dimtedit" "DIMTEDIT Right -> right end of the dimension line"
    (function (lambda () (tedit--author (list "_Right")))))
  (cad-probe-capture "dimtedit" "DIMTEDIT Center -> centred along the dimension line"
    (function (lambda () (tedit--author (list "_Center")))))
  (cad-probe-capture "dimtedit" "DIMTEDIT Angle 45 -> which group / unit holds the text rotation"
    (function (lambda () (tedit--author (list "_Angle" "45")))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
