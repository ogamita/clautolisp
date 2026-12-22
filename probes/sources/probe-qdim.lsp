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
                        " 42=" (qd--val (cdr (assoc 42 ed)))
                        " 70&7=" (itoa (logand (cdr (assoc 70 ed)) 7))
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

(defun cad-probe-run-qdim-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  ;; select both lines, end selection, position the dimension line (Continuous is the
  ;; default option) at (0,5).
  (cad-probe-capture "qdim" "QDIM Continuous (2 lines, position) at (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "0,5")))))
  ;; explicit Continuous keyword then the position.
  (cad-probe-capture "qdim" "QDIM _Continuous keyword then position (0,5)"
    (function (lambda () (qd--author (list 'L1 'L2 "" "_Continuous" "0,5")))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
