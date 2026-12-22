;;;; probes/sources/probe-dim.lsp
;;;;
;;;; The DIM general dimensioning command (AutoCAD 2016+ / BricsCAD): learn the
;;;; per-object sub-keyword flow for clautolisp %cmd-dim slice 2
;;;; (feat-cadgui-interactive-dim-command). After you pick an object, DIM offers
;;;; sub-keywords that override the inferred type:
;;;;   - a LINE   -> Horizontal / Vertical / Aligned / Rotated <angle> (orientation);
;;;;   - a CIRCLE -> Radius / Diameter;
;;;;   - an ARC   -> Radius / Diameter / Jogged / arc Length.
;;;; This probe drives each path and reports the created dimension's type (70 & 7),
;;;; measurement (42) and rotation (50), plus LASTPROMPT, so the exact token flow and
;;;; default per object kind are pinned from the vendor rather than guessed.
;;;;
;;;; Geometry: a LINE (0,0)-(10,0) picked at (5,0); a CIRCLE (0,0) r5 picked at (5,0);
;;;; a quarter ARC centre (0,0) r10 through (10,0),(7.07,7.07),(0,10) picked at (10,0).

(defun di--val (v)
  (cond ((null v) "nil")
        ((and (listp v) (numberp (car v)))
         (strcat "(" (rtos (car v) 2 3) "," (rtos (cadr v) 2 3) ")"))
        ((= (type v) 'REAL) (rtos v 2 4))
        ((= (type v) 'INT) (itoa v))
        ((= (type v) 'STR) (strcat "\"" v "\""))
        (t "?")))

;; the DIMENSION entities created after ename BEFORE: each one's type bits (70 & 7),
;; measurement (42), and rotation (50, radians) when present.
(defun di--dims (before / e s ed n)
  (setq s "" n 0)
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq ed (entget e))
    (if (= (cdr (assoc 0 ed)) "DIMENSION")
      (progn
        (setq n (1+ n))
        (setq s (strcat s " #" (itoa n)
                        " 70=" (di--val (cdr (assoc 70 ed)))
                        " &7=" (itoa (logand (cdr (assoc 70 ed)) 7))
                        " 42=" (di--val (cdr (assoc 42 ed)))
                        (if (assoc 50 ed) (strcat " 50=" (di--val (cdr (assoc 50 ed)))) "")
                        (if (assoc 1 ed) (strcat " 1=" (di--val (cdr (assoc 1 ed)))) "")
                        ";"))))
    (setq e (entnext e)))
  (strcat "dims " (itoa n) ":" s))

;; author one entity via thunk MKFN, run (command "_.DIM" . ARGS) (literal pick-point
;; and keyword strings), report the created dimensions + LASTPROMPT, then erase all.
(defun di--run (mkfn args / before e tmp row)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply mkfn '())
  (vl-catch-all-apply (function (lambda () (apply 'command (cons "_.DIM" args)))) '())
  (command)
  (setq row (strcat (di--dims before) " LASTPROMPT=\"" (getvar "LASTPROMPT") "\""))
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq tmp e e (entnext e))
    (vl-catch-all-apply (function (lambda () (entdel tmp))) '()))
  row)

(defun di--line () (command "_.LINE" "0,0" "10,0" ""))
(defun di--circle () (command "_.CIRCLE" "0,0" "5"))
(defun di--arc () (command "_.ARC" "10,0" "7.0710678,7.0710678" "0,10"))

(defun cad-probe-run-dim-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  ;; --- LINE: default + orientation overrides --------------------------------
  (cad-probe-capture "dim" "DIM line default pick (5,0) place (5,3)"
    (function (lambda () (di--run 'di--line '("5,0" "5,3" "")))))
  (cad-probe-capture "dim" "DIM line _Horizontal"
    (function (lambda () (di--run 'di--line '("5,0" "_Horizontal" "5,3" "")))))
  (cad-probe-capture "dim" "DIM line _Vertical"
    (function (lambda () (di--run 'di--line '("5,0" "_Vertical" "5,3" "")))))
  (cad-probe-capture "dim" "DIM line _Aligned"
    (function (lambda () (di--run 'di--line '("5,0" "_Aligned" "5,3" "")))))
  (cad-probe-capture "dim" "DIM line _Rotated 30"
    (function (lambda () (di--run 'di--line '("5,0" "_Rotated" "30" "5,3" "")))))

  ;; --- CIRCLE: default + Radius / Diameter ----------------------------------
  (cad-probe-capture "dim" "DIM circle default pick (5,0) place (10,0)"
    (function (lambda () (di--run 'di--circle '("5,0" "10,0" "")))))
  (cad-probe-capture "dim" "DIM circle _Radius"
    (function (lambda () (di--run 'di--circle '("5,0" "_Radius" "10,0" "")))))
  (cad-probe-capture "dim" "DIM circle _Diameter"
    (function (lambda () (di--run 'di--circle '("5,0" "_Diameter" "10,0" "")))))

  ;; --- ARC: default + Radius / Diameter / Jogged / arc Length ---------------
  (cad-probe-capture "dim" "DIM arc default pick (10,0) place (20,20)"
    (function (lambda () (di--run 'di--arc '("10,0" "20,20" "")))))
  (cad-probe-capture "dim" "DIM arc _Radius"
    (function (lambda () (di--run 'di--arc '("10,0" "_Radius" "20,20" "")))))
  (cad-probe-capture "dim" "DIM arc _Diameter"
    (function (lambda () (di--run 'di--arc '("10,0" "_Diameter" "20,20" "")))))
  (cad-probe-capture "dim" "DIM arc _Jogged"
    (function (lambda () (di--run 'di--arc '("10,0" "_Jogged" "20,20" "15,8" "")))))
  (cad-probe-capture "dim" "DIM arc _Length (arc length)"
    (function (lambda () (di--run 'di--arc '("10,0" "_Length" "20,20" "")))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
