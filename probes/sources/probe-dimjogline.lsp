;;;; probes/sources/probe-dimjogline.lsp
;;;;
;;;; DIMJOGLINE's effect on a linear dimension's (entget) report and its block, to
;;;; learn how a dimension-line jog (the "not to scale" zigzag) is stored, so cador
;;;; can reproduce it (see deferred-dim-star-mutation-commands, the geometry batch).
;;;; DIMJOGLINE Add adds a jog to a linear dimension's dimension line at a point (or
;;;; a default position); Remove removes it. We do not know which DXF groups carry
;;;; the jog, so this probe DIFFS the dimension's group codes before and after and
;;;; reports what appeared or changed, plus whether the anonymous *D block gained
;;;; member entities (the drawn zigzag).
;;;;
;;;; What we want to learn:
;;;;   - which group codes DIMJOGLINE Add adds / changes on the DIMENSION (a point
;;;;     group for the jog location? a flag? a scalar?);
;;;;   - whether the drawn jog is a new member of the dimension's block (member
;;;;     count delta), i.e. whether cador must add block geometry;
;;;;   - whether DIMJOGLINE Remove reverts the entget to its pre-jog state.
;;;;
;;;; (entget) is the instrument (the APP form). The (ename ...) selection and the
;;;; jog point need no on-screen pick (headless accoreconsole has no viewport):
;;;; DIMJOGLINE takes the dimension as an ename and a point.

;; a sorted, de-duplicated list of the group codes present in entget list ED.
(defun jog--codes (ed / codes)
  (setq codes '())
  (foreach pair ed
    (if (and (= (type (car pair)) 'INT) (not (member (car pair) codes)))
      (setq codes (cons (car pair) codes))))
  (vl-sort codes '<))

;; a short token for one group's value (point, real, int, string, or ?).
(defun jog--val (v)
  (cond
    ((null v) "nil")
    ((and (listp v) (numberp (car v)))
     (strcat "(" (rtos (car v) 2 3) "," (rtos (cadr v) 2 3) ")"))
    ((= (type v) 'REAL) (rtos v 2 4))
    ((= (type v) 'INT) (itoa v))
    ((= (type v) 'STR) (strcat "\"" v "\""))
    (t "?")))

;; the number of entities belonging to block named NM (its member count), via the
;; block table record's first entity (assoc -2) walked with entnext.
(defun jog--block-count (nm / n e)
  (setq n 0)
  (if nm
    (progn
      (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm))))
      (while e
        (setq n (1+ n))
        (setq e (entnext e)))))
  n)

;; a one-line summary of block NM's members from index SKIP onward (0-based): for
;; each, "TYPE 10=(..) 11=(..)" -- the geometry of the members the jog appended.
(defun jog--members-from (nm skip / e i s ed)
  (setq s "" i 0)
  (if nm (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm)))))
  (while e
    (if (>= i skip)
      (progn
        (setq ed (entget e))
        (setq s (strcat s " " (cdr (assoc 0 ed))
                        (if (assoc 10 ed) (strcat " 10=" (jog--val (cdr (assoc 10 ed)))) "")
                        (if (assoc 11 ed) (strcat " 11=" (jog--val (cdr (assoc 11 ed)))) "")
                        ";"))))
    (setq i (1+ i))
    (setq e (entnext e)))
  s)

;; dump ALL LINE members of block NM, each as "10=(..) 11=(..) len=L", so the short
;; zigzag segments (len ~ text height) can be told apart from the long dimension/
;; extension lines even when the vendor rewrites the whole block (the jog is not simply
;; appended -- see the SPEC-UNCERTAIN note in command-dimension.lisp). Non-LINE members
;; are reported by type only.
(defun jog--all-lines (nm / e s ed ty p q len)
  (setq s "")
  (if nm (setq e (cdr (assoc -2 (tblsearch "BLOCK" nm)))))
  (while e
    (setq ed (entget e) ty (cdr (assoc 0 ed)))
    (if (= ty "LINE")
      (progn
        (setq p (cdr (assoc 10 ed)) q (cdr (assoc 11 ed)))
        (setq len (distance p q))
        (setq s (strcat s " LINE 10=" (jog--val p) " 11=" (jog--val q)
                        " len=" (rtos len 2 3) ";")))
      (setq s (strcat s " " ty ";")))
    (setq e (entnext e)))
  s)

;; author a horizontal DIMLINEAR, diff its entget across (command "_.DIMJOGLINE"
;; . ARGS) -- each 'DIM in ARGS is replaced by the authored dimension's ename --
;; report the added/changed codes with their new values and the block-member delta,
;; then erase.
(defun jog--author (args / before dim ed0 c0 blk n0 ed1 c1 n1 added changed row filled)
  (command)
  (setq before (entlast))
  (vl-catch-all-apply (function (lambda () (command "_.DIMLINEAR" "0,0" "10,0" "5,3"))) '())
  (setq dim (entlast))
  (if (and dim (not (eq dim before)))
    (progn
      (setq ed0 (entget dim) c0 (jog--codes ed0))
      (setq blk (cdr (assoc 2 ed0)) n0 (jog--block-count blk))
      (setq filled (mapcar (function (lambda (x) (if (eq x 'DIM) dim x))) args))
      (vl-catch-all-apply (function (lambda ()
        (apply 'command (cons "_.DIMJOGLINE" filled)))) '())
      (command)
      (setq ed1 (entget dim) c1 (jog--codes ed1))
      (setq blk (cdr (assoc 2 ed1)) n1 (jog--block-count blk))
      (setq added "" changed "")
      (foreach code c1
        (if (not (member code c0))
          (setq added (strcat added " " (itoa code) "=" (jog--val (cdr (assoc code ed1)))))
          (if (not (equal (cdr (assoc code ed0)) (cdr (assoc code ed1))))
            (setq changed (strcat changed " " (itoa code)
                                  ":" (jog--val (cdr (assoc code ed0)))
                                  "->" (jog--val (cdr (assoc code ed1))))))))
      (setq row (strcat "members " (itoa n0) "->" (itoa n1)
                        " added[" added " ] changed[" changed " ]"
                        " all-lines{" (jog--all-lines blk) "}")))
    (setq row "(no-dim)"))
  (if before (setq dim (entnext before)) (setq dim (entnext)))
  (while dim
    (setq before dim dim (entnext dim))
    (vl-catch-all-apply (function (lambda () (entdel before))) '()))
  row)

(defun cad-probe-run-dimjogline-probes (/ dzin)
  (setq dzin (getvar "DIMZIN"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0))) '())

  ;; DIMJOGLINE prompts "Select dimension to add jog or [Remove]:" then "Specify
  ;; jog location (or press ENTER):" -- adding is implicit (select the dimension),
  ;; only Remove is a keyword. So the invocation is (dimension jog-point-or-enter).
  (cad-probe-capture "dimjogline" "DIMJOGLINE add at a point (3,3) -> entget + block delta"
    (function (lambda () (jog--author (list 'DIM "3,3")))))
  (cad-probe-capture "dimjogline" "DIMJOGLINE add default position (Enter) -> entget + block delta"
    (function (lambda () (jog--author (list 'DIM "")))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin))) '())
  (princ))

(princ)
