;;;; probes/sources/probe-diminspect.lsp
;;;;
;;;; DIMINSPECT's effect on a linear dimension, to learn how an inspection dimension
;;;; (the frame + label + inspection-rate fields AutoCAD wraps around a dimension's
;;;; text) is stored, so cador can reproduce it (see deferred-dim-star-mutation-
;;;; commands, the geometry batch). DIMINSPECT is a DIALOG command in AutoCAD, so the
;;;; first thing to learn is whether it is scriptable at all under headless
;;;; accoreconsole (no modal dialog can appear); this probe tries (command
;;;; "_.DIMINSPECT" ...) and the dash form, and reports LASTPROMPT, the entget diff
;;;; (including xdata / xdictionary) and the block member delta.
;;;;
;;;; What we want to learn:
;;;;   - whether DIMINSPECT runs headless (it may require the dialog -> no-op / error);
;;;;   - if it runs, which group codes / xdata it adds (the inspection frame shape,
;;;;     label and rate), and whether the frame is block geometry.

(defun ins--codes (ed / codes)
  (setq codes '())
  (foreach pair ed
    (if (and (= (type (car pair)) 'INT) (not (member (car pair) codes)))
      (setq codes (cons (car pair) codes))))
  (vl-sort codes '<))

(defun ins--val (v)
  (cond
    ((null v) "nil")
    ((and (listp v) (numberp (car v)))
     (strcat "(" (rtos (car v) 2 3) "," (rtos (cadr v) 2 3) ")"))
    ((= (type v) 'REAL) (rtos v 2 4))
    ((= (type v) 'INT) (itoa v))
    ((= (type v) 'STR) (strcat "\"" v "\""))
    (t "?")))

(defun ins--block-count (nm / n e)
  (setq n 0)
  (if nm
    (progn
      (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm))))
      (while e (setq n (1+ n)) (setq e (entnext e)))))
  n)

;; the xdata applications present on DIM (names from entget's -3 lists), joined.
(defun ins--xapps (dim / ed s)
  (setq ed (entget dim '("*")) s "")
  (foreach pair ed
    (if (= (car pair) -3)
      (foreach app (cdr pair)
        (setq s (strcat s " " (car app))))))
  s)

(defun ins--xcount (dim / ed)
  (setq ed (entget dim '("*")))
  (length (vl-remove-if-not (function (lambda (p) (member (car p) '(-3 360)))) ed)))

;; author a horizontal DIMLINEAR, run (command . CMD) -- 'DIM -> the dimension's
;; ename -- report LASTPROMPT, the entget-code diff (xdata-inclusive, with the new
;; values), the xdata application names, and the block delta.
(defun ins--author (cmd / before dim ed0 c0 blk n0 x0 ed1 c1 n1 x1 added changed row filled)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "5,3"))) '())
  (setq dim (entlast))
  (if (and dim (not (eq dim before)))
    (progn
      (setq ed0 (entget dim '("*")) c0 (ins--codes ed0))
      (setq blk (cdr (assoc 2 ed0)) n0 (ins--block-count blk) x0 (ins--xcount dim))
      (setq filled (mapcar (function (lambda (x) (if (eq x 'DIM) dim x))) cmd))
      (vl-catch-all-apply (function (lambda () (apply 'command filled))) '())
      (command)
      (setq ed1 (entget dim '("*")) c1 (ins--codes ed1))
      (setq blk (cdr (assoc 2 ed1)) n1 (ins--block-count blk) x1 (ins--xcount dim))
      (setq added "" changed "")
      (foreach code c1
        (if (not (member code c0))
          (setq added (strcat added " " (itoa code) "=" (ins--val (cdr (assoc code ed1)))))
          (if (not (equal (cdr (assoc code ed0)) (cdr (assoc code ed1))))
            (setq changed (strcat changed " " (itoa code)
                                  ":" (ins--val (cdr (assoc code ed0)))
                                  "->" (ins--val (cdr (assoc code ed1))))))))
      (setq row (strcat "members " (itoa n0) "->" (itoa n1)
                        " xdata " (itoa x0) "->" (itoa x1)
                        " xapps[" (ins--xapps dim) " ]"
                        " added[" added " ] changed[" changed " ]"
                        " LASTPROMPT=\"" (getvar "LASTPROMPT") "\"")))
    (setq row "(no-dim)"))
  (if before (setq dim (entnext before)) (setq dim (entnext)))
  (while dim
    (setq before dim dim (entnext dim))
    (vl-catch-all-apply (function (lambda () (entdel before))) '()))
  row)

(defun cad-probe-run-diminspect-probes ()
  ;; Incrementally drive -DIMINSPECT, one more token each time, reporting the prompt
  ;; reached so the exact flow after "Add inspection data or [Remove] <Add>" can be
  ;; read off (the plain "" / "_Add" responses did not advance it).
  (cad-probe-capture "diminspect" "step 1: dim only"
    (function (lambda () (ins--author (list "_.-DIMINSPECT" 'DIM)))))
  (cad-probe-capture "diminspect" "step 2: dim, end-selection"
    (function (lambda () (ins--author (list "_.-DIMINSPECT" 'DIM "")))))
  (cad-probe-capture "diminspect" "step 3a: dim, end, Add-keyword _Add"
    (function (lambda () (ins--author (list "_.-DIMINSPECT" 'DIM "" "_Add")))))
  (cad-probe-capture "diminspect" "step 3b: dim, end, letter A"
    (function (lambda () (ins--author (list "_.-DIMINSPECT" 'DIM "" "A")))))
  (cad-probe-capture "diminspect" "step 3c: dim, end, Round directly"
    (function (lambda () (ins--author (list "_.-DIMINSPECT" 'DIM "" "_Round")))))
  (princ))

(princ)
