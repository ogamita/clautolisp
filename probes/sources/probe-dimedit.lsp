;;;; probes/sources/probe-dimedit.lsp
;;;;
;;;; DIMEDIT's effect on a dimension's (entget) report, to confirm the entget
;;;; deltas cador's DIMEDIT (New / Rotate / Oblique) assumes (see
;;;; deferred-dim-star-mutation-commands). For each option we author a known
;;;; horizontal DIMLINEAR (measurement 10), apply the edit, read back the group-1
;;;; text override, group 42 (measurement), group 52 (obliquing angle) and group 53
;;;; (text rotation), then erase it.
;;;;
;;;; What we want to learn:
;;;;   - New "FOO": is group 1 set to "FOO" (and does <> stay literal in group 1,
;;;;     the measured value being substituted only for display)?
;;;;   - New "": does group 1 clear (restoring the measurement)?
;;;;   - Rotate 45: which group holds the text rotation (53) and its UNIT (radians
;;;;     ~0.785 vs degrees 45)?
;;;;   - Oblique 15: group 52's value and UNIT, and (for the deferred slant work)
;;;;     how the extension lines are slanted in the anonymous block.
;;;;
;;;; (entget) is the instrument (angles in radians, the APP form) -- what cador must
;;;; match. Coordinate input and the (ename ...) selection need no on-screen pick.

(defun dimed--g (ed code / v)
  (setq v (cdr (assoc code ed)))
  (cond
    ((null v) "nil")
    ((listp v) (strcat "(" (rtos (car v) 2 3) " " (rtos (cadr v) 2 3) ")"))
    ((numberp v) (rtos v 2 4))
    ((= (type v) 'STR) (strcat "\"" v "\""))
    (t "?")))

(defun dimed--row (dim / ed)
  (if (and dim (= (type dim) 'ENAME))
    (progn
      (setq ed (entget dim))
      (strcat (cdr (assoc 0 ed))
              " 1=" (dimed--g ed 1)
              " 42=" (dimed--g ed 42)
              " 52=" (dimed--g ed 52)
              " 53=" (dimed--g ed 53)))
    "(no-dim)"))

;; author a horizontal DIMLINEAR, apply OPTS as (command "_.DIMEDIT" . OPTS) with
;; the dimension spliced where the symbol DIM appears, read its row, erase, return.
(defun dimed--author (opts / before dim row e nxt filled)
  (command)                      ; cancel any command a previous case left half-open
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda ()
    (command "_.DIMLINEAR" "0,0" "10,0" "5,3"))) '())
  (setq dim (entlast))
  (if (and dim (not (eq dim before)))
    (progn
      (setq filled (mapcar (function (lambda (x) (if (eq x 'DIM) dim x))) opts))
      (vl-catch-all-apply (function (lambda ()
        (apply 'command (cons "_.DIMEDIT" filled)))) '())
      (command)                  ; close DIMEDIT if it left a prompt open
      (setq row (dimed--row dim)))
    (setq row "(no-dim)"))
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq nxt (entnext e))
    (vl-catch-all-apply (function (lambda () (entdel e))) '())
    (setq e nxt))
  row)

(defun cad-probe-run-dimedit-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  (cad-probe-capture "dimedit" "DIMEDIT New FOO -> group 1 override"
    (function (lambda () (dimed--author (list "_New" "FOO" 'DIM "")))))
  (cad-probe-capture "dimedit" "DIMEDIT New W=<> -> does group 1 keep <> literal"
    (function (lambda () (dimed--author (list "_New" "W=<>" 'DIM "")))))
  (cad-probe-capture "dimedit" "DIMEDIT New (empty) -> group 1 cleared, measurement restored"
    (function (lambda () (dimed--author (list "_New" "" 'DIM "")))))
  (cad-probe-capture "dimedit" "DIMEDIT Rotate 45 -> which group / unit holds the text rotation"
    (function (lambda () (dimed--author (list "_Rotate" "45" 'DIM "")))))
  (cad-probe-capture "dimedit" "DIMEDIT Oblique 15 -> group 52 value / unit"
    (function (lambda () (dimed--author (list "_Oblique" 'DIM "" "15")))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
