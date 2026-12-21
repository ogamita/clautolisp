;;;; probes/sources/probe-dimarc.lsp
;;;;
;;;; DIMARC (arc-length dimension) text: the arc-length SYMBOL and where it
;;;; sits, under DIMARCSYM (0 preceding the text, 1 above it, 2 none), and how
;;;; it combines with DIMPOST. The measurement is the arc LENGTH (radius *
;;;; sweep), formatted in linear units like a linear dimension; the only vendor
;;;; unknown for clautolisp's cador DIMARC is the symbol glyph and its placement.
;;;;
;;;; A quarter arc of radius 10 (0..90 deg) has length 10 * pi/2 = 15.70796...,
;;;; so at DIMLUNIT 2 / DIMDEC 1 the number is "15,7" (or "15.7").
;;;;
;;;; Ground truth is the text drawn inside the dimension's anonymous block
;;;; (group 2). The arc is selected with an (ename pick-point) pair, which needs
;;;; no on-screen pick (headless accoreconsole has no viewport).
;;;;
;;;; Portability: no reliance on `or' returning a value; every record via
;;;; cad-probe-capture.

(defun dimarc--block-text (dim / bname bed e ed typ result)
  (setq result "")
  (setq bname (cdr (assoc 2 (entget dim))))
  (if bname
    (progn
      (setq bed (tblsearch "BLOCK" bname))
      (if bed
        (progn
          (setq e (cdr (assoc -2 bed)))
          (while e
            (setq ed (entget e))
            (setq typ (cdr (assoc 0 ed)))
            (if (and (member typ '("MTEXT" "TEXT")) (cdr (assoc 1 ed)))
              (setq result (strcat result (cdr (assoc 1 ed)))))
            (setq e (entnext e)))))))
  result)

;; Dimension a quarter arc (radius 10) under DIMARCSYM = ARCSYM and DIMPOST =
;; POST, read the drawn text, erase it, return the text. Both sysvars restored.
(defun dimarc--one (arcsym post / savesym savep arc onpt locpt dim txt)
  (setq savesym (getvar "DIMARCSYM"))
  (setq savep   (getvar "DIMPOST"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMARCSYM" arcsym))) '())
  (setvar "DIMPOST" post)
  (setq arc (entmakex (list (cons 0 "ARC")
                            (cons 10 (list 0.0 0.0 0.0))
                            (cons 40 10.0)
                            (cons 50 0.0)
                            (cons 51 (/ pi 2.0)))))
  (setq onpt  (list 10.0 0.0 0.0))          ; a point on the arc (angle 0)
  (setq locpt (list 20.0 20.0 0.0))
  (command "_.DIMARC" (list arc onpt) locpt)
  (setq dim (entlast))
  ;; An arc-length dimension's entity type is not "DIMENSION" (it is
  ;; ARC_DIMENSION); accept any last entity that carries a group-2 anonymous
  ;; block, and prefix the drawn text with the type for the record.
  (if (and dim (not (eq dim arc)) (cdr (assoc 2 (entget dim))))
    (progn
      (setq txt (strcat (cdr (assoc 0 (entget dim))) ": " (dimarc--block-text dim)))
      (vl-catch-all-apply (function (lambda () (entdel dim))) '()))
    (setq txt "(no-dim)"))
  (if arc (vl-catch-all-apply (function (lambda () (entdel arc))) '()))
  (vl-catch-all-apply (function (lambda () (setvar "DIMARCSYM" savesym))) '())
  (setvar "DIMPOST" savep)
  txt)

(defun cad-probe-run-dimarc-probes (/ dlu ddec dzin dsep)
  (setq dlu  (getvar "DIMLUNIT"))
  (setq ddec (getvar "DIMDEC"))
  (setq dzin (getvar "DIMZIN"))
  (setq dsep (getvar "DIMDSEP"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMLUNIT" 2))) '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDEC" 1)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDSEP" 46))) '())

  (cad-probe-capture "dimarc" "DIMARCSYM 0 (preceding) DIMPOST \"\""
    (function (lambda () (dimarc--one 0 ""))))
  (cad-probe-capture "dimarc" "DIMARCSYM 1 (above) DIMPOST \"\""
    (function (lambda () (dimarc--one 1 ""))))
  (cad-probe-capture "dimarc" "DIMARCSYM 2 (none) DIMPOST \"\""
    (function (lambda () (dimarc--one 2 ""))))
  (cad-probe-capture "dimarc" "DIMARCSYM 0 (preceding) DIMPOST \"mm\""
    (function (lambda () (dimarc--one 0 "mm"))))
  (cad-probe-capture "dimarc" "DIMARCSYM 0 (preceding) DIMPOST \"[<>]\""
    (function (lambda () (dimarc--one 0 "[<>]"))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMLUNIT" dlu)))  '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDEC" ddec)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDSEP" dsep)))  '())
  (princ))

(princ)
