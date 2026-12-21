;;;; probes/sources/probe-dimdefpoints.lsp
;;;;
;;;; Dimension DEFINITION POINTS as the vendor's (entget) reports them, to settle
;;;; deferred-dimension-defpoint-angles-and-arc and the angular half of item 2 in
;;;; deferred-cadgui-dimensioning-depth. For each dimension type we author one
;;;; with known coordinates, read back the raw group codes 10 / 13 / 14 / 15 / 16
;;;; / 50 / 51 / 52 / 70 and the AcDb* subclass markers (group 100), and erase it.
;;;;
;;;; What we want to learn:
;;;;   - rotated (linear) dimensions: is group 50 present, and is it 0 for a
;;;;     horizontal vs pi/2 (radians) or 90 (degrees) for a vertical DIMLINEAR?
;;;;     i.e. the entget UNIT of group 50, and the horizontal/vertical value;
;;;;   - the group-15 point on radius / diameter dimensions;
;;;;   - the group 10 / 13 / 14 / 15 / 16 layout of a 3-point angular dimension;
;;;;   - the group 10 / 13 / 14 of an ordinate dimension;
;;;;   - AcDbArcDimension (DIMARC) and AcDbRadialDimensionLarge (DIMJOGGED) own
;;;;     definition-point groups, absent from the public DXF tables;
;;;;   - how DIMCONTINUE / DIMBASELINE builds a continued ANGULAR segment (which
;;;;     ray is shared, the arc radius): author an angular dim, continue it, read
;;;;     the new dimension's groups.
;;;;
;;;; (entget) is the instrument, not DXFOUT: clautolisp emulates the AutoLISP
;;;; (entget) representation (angles in radians, the APP form), which is what
;;;; cador must match -- not the DXF file encoding (degrees).
;;;;
;;;; Points selected on a circle/arc use an (ename pick-point) pair, which needs
;;;; no on-screen pick (headless accoreconsole has no viewport). DIMLINEAR /
;;;; ALIGNED / ANGULAR / ORDINATE take coordinate input, which needs none either.
;;;; Portability: every record via cad-probe-capture; no reliance on `or' value.

;; One group code's value as a parseable token: a point as "(x y)", a real as a
;; fixed-decimal number (rtos mode 2, so independent of DIMLUNIT), nil as "nil".
(defun defpt--g (ed code / v)
  (setq v (cdr (assoc code ed)))
  (cond
    ((null v) "nil")
    ((listp v) (strcat "(" (rtos (car v) 2 3) " " (rtos (cadr v) 2 3) ")"))
    ((numberp v) (rtos v 2 4))
    (t "?")))

;; group-70 as an integer token.
(defun defpt--g70 (ed / v)
  (setq v (cdr (assoc 70 ed)))
  (if v (itoa (fix v)) "nil"))

;; all AcDb* subclass markers (group 100), joined with "/".
(defun defpt--subs (ed / s)
  (setq s "")
  (foreach pr ed (if (= 100 (car pr)) (setq s (strcat s "/" (cdr pr)))))
  s)

;; one dimension's definition-point row.
(defun defpt--row (dim / ed)
  (if (and dim (= (type dim) 'ENAME))
    (progn
      (setq ed (entget dim))
      (strcat (cdr (assoc 0 ed))
              " sub=" (defpt--subs ed)
              " 70=" (defpt--g70 ed)
              " 10=" (defpt--g ed 10)
              " 13=" (defpt--g ed 13)
              " 14=" (defpt--g ed 14)
              " 15=" (defpt--g ed 15)
              " 16=" (defpt--g ed 16)
              " 50=" (defpt--g ed 50)
              " 51=" (defpt--g ed 51)
              " 52=" (defpt--g ed 52)))
    "(no-dim)"))

;; run CMD-AND-ARGS (a list passed to (command ...)), read the resulting last
;; entity's defpoint row, erase every entity created since START, return the row.
(defun defpt--author (thunk / before dim row e nxt)
  (setq before (entlast))
  (vl-catch-all-apply thunk '())
  (setq dim (entlast))
  (if (and dim (not (eq dim before)))
    (setq row (defpt--row dim))
    (setq row "(no-dim)"))
  ;; erase everything created after BEFORE
  (if before (setq e (entnext before)) (setq e (entnext)))
  (while e
    (setq nxt (entnext e))
    (vl-catch-all-apply (function (lambda () (entdel e))) '())
    (setq e nxt))
  row)

(defun dimdef--circle (r / )
  (entmakex (list (cons 0 "CIRCLE") (cons 10 (list 0.0 0.0 0.0)) (cons 40 r))))

(defun cad-probe-run-dimdefpoints-probes (/ dzin dsep circ arc)
  (setq dzin (getvar "DIMZIN"))
  (setq dsep (getvar "DIMDSEP"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDSEP" 46))) '())

  ;; --- linear / aligned / angular / ordinate: coordinate input ---------------
  (cad-probe-capture "dimdefpoints" "DIMLINEAR horizontal (0,0)-(10,0) dimline y=3"
    (function (lambda ()
      (defpt--author (function (lambda ()
        (command "_.DIMLINEAR" "0,0" "10,0" "5,3")))))))
  (cad-probe-capture "dimdefpoints" "DIMLINEAR vertical (0,0)-(0,10) dimline x=3"
    (function (lambda ()
      (defpt--author (function (lambda ()
        (command "_.DIMLINEAR" "0,0" "0,10" "3,5")))))))
  (cad-probe-capture "dimdefpoints" "DIMALIGNED (0,0)-(10,5) through (3,8)"
    (function (lambda ()
      (defpt--author (function (lambda ()
        (command "_.DIMALIGNED" "0,0" "10,5" "3,8")))))))
  (cad-probe-capture "dimdefpoints" "DIMANGULAR 3-point vertex(0,0) rays(5,0)(0,5) arc(3,3)"
    (function (lambda ()
      (defpt--author (function (lambda ()
        (command "_.DIMANGULAR" "" "0,0" "5,0" "0,5" "3,3")))))))
  (cad-probe-capture "dimdefpoints" "DIMORDINATE feature(4,7) leader(4,12)"
    (function (lambda ()
      (defpt--author (function (lambda ()
        (command "_.DIMORDINATE" "4,7" "4,12")))))))

  ;; --- radius / diameter / jogged / arc: (ename point) selection --------------
  (cad-probe-capture "dimdefpoints" "DIMRADIUS circle r5 pick(5,0) text(10,0)"
    (function (lambda ()
      (defpt--author (function (lambda (/ c)
        (setq c (dimdef--circle 5.0))
        (command "_.DIMRADIUS" (list c (list 5.0 0.0 0.0)) "10,0")))))))
  (cad-probe-capture "dimdefpoints" "DIMDIAMETER circle r5 pick(5,0) text(10,0)"
    (function (lambda ()
      (defpt--author (function (lambda (/ c)
        (setq c (dimdef--circle 5.0))
        (command "_.DIMDIAMETER" (list c (list 5.0 0.0 0.0)) "10,0")))))))
  (cad-probe-capture "dimdefpoints" "DIMJOGGED circle r5 pick(5,0) center(5,5) dimline(15,0) jog(10,2)"
    (function (lambda ()
      (defpt--author (function (lambda (/ c)
        (setq c (dimdef--circle 5.0))
        (command "_.DIMJOGGED" (list c (list 5.0 0.0 0.0)) "5,5" "15,0" "10,2")))))))
  (cad-probe-capture "dimdefpoints" "DIMARC quarter arc r10 loc(20,20)"
    (function (lambda ()
      (defpt--author (function (lambda (/ a)
        (setq a (entmakex (list (cons 0 "ARC") (cons 10 (list 0.0 0.0 0.0))
                                (cons 40 10.0) (cons 50 0.0) (cons 51 (/ pi 2.0)))))
        (command "_.DIMARC" (list a (list 10.0 0.0 0.0)) "20,20")))))))

  ;; --- angular DIMCONTINUE / DIMBASELINE: the continued segment ----------------
  ;; Author a 3-point angular base (vertex 0,0 rays to 5,0 and 0,5 arc 3,3), then
  ;; continue with a new ray endpoint; read the NEW dimension's groups to learn
  ;; which ray is shared and the arc radius. Also the baseline form.
  ;; DIMCONTINUE / DIMBASELINE loop: after the point run, an empty response ends
  ;; point entry and the command then asks "Select continued dimension:" -- a
  ;; SECOND empty response exits. Both trailing "" are required, or the command
  ;; loop stays open and swallows whatever the next probe case issues (which is
  ;; exactly what corrupted the first baseline reading). The explicit leading ""
  ;; cancels any command left half-open by a previous case before authoring.
  (cad-probe-capture "dimdefpoints" "angular DIMCONTINUE new ray (-5,5) -> new segment groups"
    (function (lambda (/ before new row)
      (command)
      (command "_.DIMANGULAR" "" "0,0" "5,0" "0,5" "3,3")
      (setq before (entlast))
      (vl-catch-all-apply (function (lambda ()
        (command "_.DIMCONTINUE" "-5,5" "" ""))) '())
      (setq new (entlast))
      (if (and new (not (eq new before)))
        (setq row (defpt--row new))
        (setq row "(no-continue)"))
      row)))
  (cad-probe-capture "dimdefpoints" "angular DIMBASELINE new ray (-5,5) -> base-then-new segment groups"
    (function (lambda (/ before baserow new row)
      (command)
      (command "_.DIMANGULAR" "" "0,0" "5,0" "0,5" "3,3")
      (setq before (entlast))
      (setq baserow (defpt--row before))             ; the base, for the shared-ray comparison
      (vl-catch-all-apply (function (lambda ()
        (command "_.DIMBASELINE" "-5,5" "" ""))) '())
      (setq new (entlast))
      (if (and new (not (eq new before)))
        (setq row (strcat "BASE " baserow " || NEW " (defpt--row new)))
        (setq row (strcat "BASE " baserow " || (no-baseline)")))
      row)))

  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin)))  '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDSEP" dsep))) '())
  (princ))

(princ)
