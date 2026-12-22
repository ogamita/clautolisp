;;;; probes/sources/probe-dimoblique.lsp
;;;;
;;;; DIMEDIT Oblique's effect on a linear dimension's (entget) group 52 AND on the
;;;; DRAWN extension-line geometry in the block, to promote cador's DIMEDIT Oblique
;;;; from data-only (it sets group 52 but does not yet slant the extension lines) to
;;;; a faithful slant (see deferred-dim-star-mutation-commands). The earlier combined
;;;; probe-dimedit read group 52 = 0 (inconclusive -- option/cancel order); this is a
;;;; dedicated, cancel-bracketed run.
;;;;
;;;; DIMEDIT Oblique: "Enter type of dimension editing [Home/New/Rotate/Oblique]:"
;;;; -> Oblique; "Select objects:" -> the dimension, "" to end; "Enter obliquing
;;;; angle (press ENTER for none):" -> the angle in degrees.
;;;;
;;;; What we want to learn:
;;;;   - group 52 after Oblique 30: the obliquing angle and its UNIT (radians
;;;;     ~0.5236 vs degrees 30);
;;;;   - the extension-line members' endpoints: do they slant by the oblique angle
;;;;     (the extension line tilts from perpendicular), and about which point?
;;;;
;;;; (entget) is the instrument (the APP form). The (ename ...) selection needs no
;;;; on-screen pick (headless accoreconsole has no viewport).

;; a token for one group's value (point as (x,y), real, int, string, or nil).
(defun obl--val (v)
  (cond
    ((null v) "nil")
    ((and (listp v) (numberp (car v)))
     (strcat "(" (rtos (car v) 2 3) "," (rtos (cadr v) 2 3) ")"))
    ((= (type v) 'REAL) (rtos v 2 4))
    ((= (type v) 'INT) (itoa v))
    ((= (type v) 'STR) (strcat "\"" v "\""))
    (t "?")))

;; the LINE members of block NM as "A->B;" of each line's 10 and 11 endpoints.
(defun obl--lines (nm / e s ed)
  (setq s "")
  (if nm (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm)))))
  (while e
    (setq ed (entget e))
    (if (= (cdr (assoc 0 ed)) "LINE")
      (setq s (strcat s " " (obl--val (cdr (assoc 10 ed)))
                      "->" (obl--val (cdr (assoc 11 ed))) ";")))
    (setq e (entnext e)))
  s)

;; author a horizontal DIMLINEAR, run DIMEDIT Oblique ANGLE (a degrees string, or
;; "" for none), report group 52 and the block LINE members, then erase.
(defun obl--author (angle / before dim blk row)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "5,3"))) '())
  (setq dim (entlast))
  (if (and dim (not (eq dim before)))
    (progn
      (vl-catch-all-apply (function (lambda ()
        (command "_.DIMEDIT" "_Oblique" dim "" angle))) '())
      (command)
      (setq blk (cdr (assoc 2 (entget dim))))
      (setq row (strcat "52=" (obl--val (cdr (assoc 52 (entget dim))))
                        " lines{" (obl--lines blk) "}")))
    (setq row "(no-dim)"))
  (if before (setq dim (entnext before)) (setq dim (entnext)))
  (while dim
    (setq before dim dim (entnext dim))
    (vl-catch-all-apply (function (lambda () (entdel before))) '()))
  row)

(defun cad-probe-run-dimoblique-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  (cad-probe-capture "dimoblique" "baseline (no oblique) -> extension-line geometry"
    (function (lambda () (obl--author ""))))
  (cad-probe-capture "dimoblique" "DIMEDIT Oblique 30 -> group 52 + slanted extension lines"
    (function (lambda () (obl--author "30"))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
