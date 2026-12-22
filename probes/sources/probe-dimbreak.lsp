;;;; probes/sources/probe-dimbreak.lsp
;;;;
;;;; DIMBREAK's effect on a linear dimension crossed by another object, to learn how
;;;; a dimension-line / extension-line BREAK (the gap AutoCAD inserts where a
;;;; dimension crosses an object) is stored, so cador can reproduce it (see
;;;; deferred-dim-star-mutation-commands, the geometry batch). DIMBREAK selects a
;;;; dimension, then a crossing object (or Auto to break at all crossings); the
;;;; dimension's lines gain a gap where they cross, the crossing object is left
;;;; intact. We do not know whether the break is stored on the DIMENSION entget or
;;;; only as block geometry, so this probe DIFFS the dimension's group codes before
;;;; and after and reports what appeared or changed, plus the block member count and
;;;; the geometry of every LINE member (to see the gap split a line into two pieces).
;;;;
;;;; What we want to learn:
;;;;   - which group codes (if any) DIMBREAK adds / changes on the DIMENSION;
;;;;   - whether a dimension-line / extension-line LINE member is SPLIT into two
;;;;     shorter segments (a gap), i.e. whether cador must edit block geometry;
;;;;   - the gap size (relate it to the DIMBREAK system variable, default 3.75).
;;;;
;;;; (entget) is the instrument (the APP form). The selections are by ename (headless
;;;; accoreconsole has no viewport); the crossing object is a vertical LINE through
;;;; the dimension at x = 5.

(defun brk--codes (ed / codes)
  (setq codes '())
  (foreach pair ed
    (if (and (= (type (car pair)) 'INT) (not (member (car pair) codes)))
      (setq codes (cons (car pair) codes))))
  (vl-sort codes '<))

(defun brk--val (v)
  (cond
    ((null v) "nil")
    ((and (listp v) (numberp (car v)))
     (strcat "(" (rtos (car v) 2 3) "," (rtos (cadr v) 2 3) ")"))
    ((= (type v) 'REAL) (rtos v 2 4))
    ((= (type v) 'INT) (itoa v))
    ((= (type v) 'STR) (strcat "\"" v "\""))
    (t "?")))

(defun brk--block-count (nm / n e)
  (setq n 0)
  (if nm
    (progn
      (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm))))
      (while e (setq n (1+ n)) (setq e (entnext e)))))
  n)

;; the LINE members of block NM as " A->B;" of each line's 10 / 11 endpoints.
(defun brk--lines (nm / e s ed)
  (setq s "")
  (if nm (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm)))))
  (while e
    (setq ed (entget e))
    (if (= (cdr (assoc 0 ed)) "LINE")
      (setq s (strcat s " " (brk--val (cdr (assoc 10 ed)))
                      "->" (brk--val (cdr (assoc 11 ed))) ";")))
    (setq e (entnext e)))
  s)

;; author a horizontal DIMLINEAR + a vertical crossing LINE, diff the dimension's
;; entget across (command "_.DIMBREAK" . ARGS) -- 'DIM -> the dimension's ename,
;; 'LIN -> the crossing line's ename -- report added/changed codes, the member-count
;; delta and every LINE member's geometry (to show the gap), then erase.
;; the count of group codes in the xdata-inclusive entget that the plain entget omits
;; (xdata -3 and any new xdictionary 360), as a crude "did the break store data" flag.
(defun brk--xcount (dim / ed)
  (setq ed (entget dim '("*")))
  (length (vl-remove-if-not (function (lambda (p) (member (car p) '(-3 360)))) ed)))

(defun brk--author (args / before dim lin ed0 c0 blk n0 x0 ed1 c1 n1 x1 added changed row filled)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "5,3"))) '())
  (setq dim (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.LINE" "5,-1" "5,6" ""))) '())
  (setq lin (entlast))
  (if (and dim (not (eq dim before)) lin (not (eq lin dim)))
    (progn
      (setq ed0 (entget dim) c0 (brk--codes ed0))
      (setq blk (cdr (assoc 2 ed0)) n0 (brk--block-count blk) x0 (brk--xcount dim))
      (setq filled (mapcar (function (lambda (x)
                                       (cond ((eq x 'DIM) dim) ((eq x 'LIN) lin) (t x))))
                           args))
      (vl-catch-all-apply (function (lambda ()
        (apply 'command (cons "_.DIMBREAK" filled)))) '())
      (command)
      ;; force a regen in case the break is associative and materialises on regen
      (vl-catch-all-apply (function (lambda () (command "_.REGEN"))) '())
      (command)
      (setq ed1 (entget dim) c1 (brk--codes ed1))
      (setq blk (cdr (assoc 2 ed1)) n1 (brk--block-count blk) x1 (brk--xcount dim))
      (setq added "" changed "")
      (foreach code c1
        (if (not (member code c0))
          (setq added (strcat added " " (itoa code) "=" (brk--val (cdr (assoc code ed1)))))
          (if (not (equal (cdr (assoc code ed0)) (cdr (assoc code ed1))))
            (setq changed (strcat changed " " (itoa code)
                                  ":" (brk--val (cdr (assoc code ed0)))
                                  "->" (brk--val (cdr (assoc code ed1))))))))
      (setq row (strcat "members " (itoa n0) "->" (itoa n1)
                        " xdata " (itoa x0) "->" (itoa x1)
                        " added[" added " ] changed[" changed " ]"
                        " lines{" (brk--lines blk) "}"
                        " LASTPROMPT=\"" (getvar "LASTPROMPT") "\"")))
    (setq row "(no-dim-or-line)"))
  (if before (setq dim (entnext before)) (setq dim (entnext)))
  (while dim
    (setq before dim dim (entnext dim))
    (vl-catch-all-apply (function (lambda () (entdel before))) '()))
  row)

(defun cad-probe-run-dimbreak-probes (/ dbrk)
  (setq dbrk (vl-catch-all-apply (function (lambda () (getvar "DIMBREAK"))) '()))

  ;; Auto: select the dimension, Enter to take the Auto default (break at every
  ;; crossing object). DIMBREAK prompts "Select a dimension to add/remove break or
  ;; [Multiple]:" then "Select object to break dimension or [Auto/Manual/Remove]
  ;; <Auto>:".
  (cad-probe-capture "dimbreak" "DIMBREAK Auto (dim, Enter) -> entget + block delta + lines"
    (function (lambda () (brk--author (list 'DIM "")))))
  ;; Explicit crossing object: select the dimension, then the line, Enter to finish.
  (cad-probe-capture "dimbreak" "DIMBREAK at a crossing line (dim, line, Enter) -> entget + block delta + lines"
    (function (lambda () (brk--author (list 'DIM 'LIN "")))))
  ;; Manual: pick two break points on the dimension line (deterministic, no object).
  ;; "Select object to break dimension or [Auto/Manual/Remove] <Auto>:" -> Manual,
  ;; then two points.
  (cad-probe-capture "dimbreak" "DIMBREAK Manual between (4,3)-(6,3) -> entget + block delta + lines"
    (function (lambda () (brk--author (list 'DIM "_Manual" "4,3" "6,3")))))

  (princ))

(princ)
