;;;; probes/sources/probe-qdim.lsp
;;;;
;;;; QDIM Continuous, the non-interactive "series from a selection set" half, to learn
;;;; how Quick Dimension turns a set of selected geometry into a chain of continuous
;;;; dimensions, so cador can reproduce it (see deferred-dim-star-mutation-commands,
;;;; the geometry batch). QDIM selects geometry, then a dimension-line position (with
;;;; Continuous the default); it extracts the geometry's points and creates a chain of
;;;; dimensions along the dimension line.
;;;;
;;;; What we want to learn:
;;;;   - how many DIMENSION entities a QDIM Continuous over N collinear segments makes,
;;;;     and each one's measurement (group 42) and type (group 70 low bits);
;;;;   - the exact token flow (does Continuous need the keyword, or is the position
;;;;     point enough?), captured via LASTPROMPT.
;;;;
;;;; Geometry: two horizontal LINEs end to end along x -- (0,0)-(10,0) and
;;;; (10,0)-(25,0) -- so the extracted x stations are 0, 10, 25 and a Continuous chain
;;;; should measure 10 then 15.

(defun qd--val (v)
  (cond ((null v) "nil")
        ((and (listp v) (numberp (car v)))
         (strcat "(" (rtos (car v) 2 3) "," (rtos (cadr v) 2 3) ")"))
        ((= (type v) 'REAL) (rtos v 2 4))
        ((= (type v) 'INT) (itoa v))
        ((= (type v) 'STR) (strcat "\"" v "\""))
        (t "?")))

;; the DIMENSION entities created after ename BEFORE, as a summary string of each
;; one's measurement (42) and type bits (70 & 7).
(defun qd--new-dims (before / e s ed n)
  (setq s "" n 0)
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq ed (entget e))
    (if (= (cdr (assoc 0 ed)) "DIMENSION")
      (progn
        (setq n (1+ n))
        (setq s (strcat s " #" (itoa n)
                        " 70=" (qd--val (cdr (assoc 70 ed)))
                        " &7=" (itoa (logand (cdr (assoc 70 ed)) 7))
                        " 42=" (qd--val (cdr (assoc 42 ed)))
                        (if (assoc 40 ed) (strcat " 40=" (qd--val (cdr (assoc 40 ed)))) "")
                        " 10=" (qd--val (cdr (assoc 10 ed)))
                        " 13=" (qd--val (cdr (assoc 13 ed)))
                        " 14=" (qd--val (cdr (assoc 14 ed))) ";"))))
    (setq e (entnext e)))
  (strcat "dims " (itoa n) ":" s))

;; author two end-to-end horizontal LINEs, run (command "_.QDIM" . ARGS) -- 'L1/'L2
;; are the line enames -- report the created dimensions and LASTPROMPT, then erase.
(defun qd--author (args / before l1 l2 filled row)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.LINE" "0,0" "10,0" ""))) '())
  (setq l1 (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.LINE" "10,0" "25,0" ""))) '())
  (setq l2 (entlast))
  (if (and l1 l2 (not (eq l1 before)) (not (eq l2 l1)))
    (progn
      (setq filled (mapcar (function (lambda (x)
                                       (cond ((eq x 'L1) l1) ((eq x 'L2) l2) (t x)))) args))
      (vl-catch-all-apply (function (lambda () (apply 'command (cons "_.QDIM" filled)))) '())
      (command)
      (setq row (strcat (qd--new-dims before)
                        " LASTPROMPT=\"" (getvar "LASTPROMPT") "\"")))
    (setq row "(no-lines)"))
  (if before (setq l1 (entnext before)) (setq l1 (entnext)))
  (while l1
    (setq before l1 l1 (entnext l1))
    (vl-catch-all-apply (function (lambda () (entdel before))) '()))
  row)

;; author two CIRCLES (centres (0,0) r 5 and (20,0) r 3), run (command "_.QDIM" .
;; ARGS) -- 'C1/'C2 the circle enames -- report the created dimensions, then erase.
(defun qd--author-circles (args / before c1 c2 filled row)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.CIRCLE" "0,0" "5"))) '())
  (setq c1 (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.CIRCLE" "20,0" "3"))) '())
  (setq c2 (entlast))
  (if (and c1 c2 (not (eq c1 before)) (not (eq c2 c1)))
    (progn
      (setq filled (mapcar (function (lambda (x)
                                       (cond ((eq x 'C1) c1) ((eq x 'C2) c2) (t x)))) args))
      (vl-catch-all-apply (function (lambda () (apply 'command (cons "_.QDIM" filled)))) '())
      (command)
      (setq row (strcat (qd--new-dims before)
                        " LASTPROMPT=\"" (getvar "LASTPROMPT") "\"")))
    (setq row "(no-circles)"))
  (if before (setq c1 (entnext before)) (setq c1 (entnext)))
  (while c1
    (setq before c1 c1 (entnext c1))
    (vl-catch-all-apply (function (lambda () (entdel before))) '()))
  row)

;; author a chain of collinear horizontal LINEs through the x coordinates XS (at y=0),
;; select them all, run (command "_.QDIM" <lines> "" . TAIL), report the created
;; dimensions + LASTPROMPT, then erase everything. Lets a probe vary the station count
;; (characterising QDIM Staggered, whose nesting depends on how many stations there are).
(defun qd--author-chain (xs tail / before ents prev x e tmp row args)
  (command)
  (setq before (entlast) ents '() prev (car xs))
  (foreach x (cdr xs)
    (vl-catch-all-apply (function (lambda ()
      (command "_.LINE" (strcat (rtos prev 2 6) ",0") (strcat (rtos x 2 6) ",0") ""))) '())
    (setq e (entlast))
    (if (and e (not (eq e before)) (not (member e ents))) (setq ents (cons e ents)))
    (setq prev x))
  (setq ents (reverse ents))
  (if ents
    (progn
      (setq args (append ents (list "") tail))
      (vl-catch-all-apply (function (lambda () (apply 'command (cons "_.QDIM" args)))) '())
      (command)
      (setq row (strcat "nlines=" (itoa (length ents)) " "
                        (qd--new-dims before) " LASTPROMPT=\"" (getvar "LASTPROMPT") "\"")))
    (setq row "(no-lines)"))
  (if before (setq tmp (entnext before)) (setq tmp (entnext)))
  (while tmp
    (setq e tmp tmp (entnext tmp))
    (vl-catch-all-apply (function (lambda () (entdel e))) '()))
  row)

(defun cad-probe-run-qdim-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  ;; select both lines, end selection, position the dimension line (Continuous is the
  ;; default option) at (0,5).
  (cad-probe-capture "qdim" "QDIM Continuous (2 lines, position) at (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "0,5")))))
  (cad-probe-capture "qdim" "QDIM _Continuous keyword then position (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_Continuous" "0,5")))))
  ;; the other series modes on the same two lines (stations 0, 10, 25)
  (cad-probe-capture "qdim" "QDIM _Baseline position (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_Baseline" "0,5")))))
  (cad-probe-capture "qdim" "QDIM _Staggered position (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_Staggered" "0,5")))))
  (cad-probe-capture "qdim" "QDIM _Ordinate position (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_Ordinate" "0,5")))))
  ;; Radius / Diameter on two circles (r 5 and r 3)
  (cad-probe-capture "qdim" "QDIM _Radius (2 circles)"
    (function (lambda () (qd--author-circles (list 'C1 'C2 "" "_Radius" "10,10")))))
  (cad-probe-capture "qdim" "QDIM _Diameter (2 circles)"
    (function (lambda () (qd--author-circles (list 'C1 'C2 "" "_Diameter" "10,10")))))

  ;; Staggered characterisation: vary the station count (2 / 3 / 4 / 5) to learn the
  ;; nesting pattern -- the 3-station run (20261222T085431Z) made only ONE dimension, so
  ;; the arrangement is not the simple chain. Continuous at 4 stations is the reference.
  (cad-probe-capture "qdim" "QDIM _Staggered 2 stations (0,10)"
    (function (lambda () (qd--author-chain '(0 10) '("_Staggered" "0,5")))))
  (cad-probe-capture "qdim" "QDIM _Staggered 3 stations (0,10,25)"
    (function (lambda () (qd--author-chain '(0 10 25) '("_Staggered" "0,5")))))
  (cad-probe-capture "qdim" "QDIM _Staggered 4 stations (0,10,25,40)"
    (function (lambda () (qd--author-chain '(0 10 25 40) '("_Staggered" "0,5")))))
  (cad-probe-capture "qdim" "QDIM _Staggered 5 stations (0,10,25,40,60)"
    (function (lambda () (qd--author-chain '(0 10 25 40 60) '("_Staggered" "0,5")))))
  (cad-probe-capture "qdim" "QDIM Continuous 4 stations (0,10,25,40) reference"
    (function (lambda () (qd--author-chain '(0 10 25 40) '("0,5")))))

  ;; the INTERACTIVE modes (for feat-cadgui-interactive-dim-command slice 3): capture
  ;; what each produces and LASTPROMPT, to learn how far the command line drives them.
  ;; datumPoint sets the ordinate datum, then an Ordinate series references it.
  (cad-probe-capture "qdim" "QDIM _datumPoint (0,0) then _Ordinate (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_datumPoint" "0,0" "_Ordinate" "0,5")))))
  ;; Edit adds / removes dimension points; capture the prompt it asks.
  (cad-probe-capture "qdim" "QDIM _Edit then position (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_Edit" "0,5")))))
  ;; seTtings is the associativity setting (a dialog on the vendors); capture the prompt.
  (cad-probe-capture "qdim" "QDIM _seTtings"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_seTtings")))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
