;;;; probes/sources/probe-dimpost-radial.lsp
;;;;
;;;; Radial / diameter dimension text: where does DIMPOST sit relative to
;;;; the automatic R / diameter (%%c) prefix?
;;;;
;;;; A radius dimension carries an automatic "R" prefix, a diameter the
;;;; diameter glyph. clautolisp's %dim-radial-text (cador command-dimension.lisp)
;;;; emits PREFIX + number but deliberately does NOT apply DIMPOST, because the
;;;; ordering was unknown (SPEC-UNCERTAIN marker; deferred-spec-research
;;;; "Radial / diameter dimension text" section). This probe settles it on the
;;;; real products.
;;;;
;;;; The question, concretely, for a radius of 12.5 at DIMLUNIT 2 / DIMDEC 1 /
;;;; DIMZIN 0 under each DIMPOST:
;;;;   ""          -> "R12.5"               (baseline)
;;;;   "mm"        -> "R12.5mm"  or "R12.5mm"? (plain suffix: before/after prefix)
;;;;   "<>"        -> "R12.5"               (bare substitution)
;;;;   "[<>]"      -> "R[12.5]" or "[R12.5]"?  (THE ordering question)
;;;;   "pre<>post" -> "Rpre12.5post" or "preR12.5post"?
;;;;
;;;; Ground truth is read from the dimension's generated anonymous block (group
;;;; 2 of the dimension entity): the MTEXT / TEXT it contains is exactly what the
;;;; product drew. We concatenate every MTEXT/TEXT group-1 string in that block.
;;;;
;;;; Portability: no reliance on `or' returning a value (BricsCAD V26 quirk);
;;;; all records go through cad-probe-capture. Entities are made with entmakex
;;;; and dimensioned with (command "_.DIMRADIUS" ...) / "_.DIMDIAMETER", which
;;;; run in AutoCAD (accoreconsole), BricsCAD (-B batch) and clautolisp alike.

;; Concatenate the text drawn inside a dimension's anonymous block.
(defun dimpost--block-text (dim / bname bed e ed typ result)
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
            (if (and (member typ '("MTEXT" "TEXT"))
                     (cdr (assoc 1 ed)))
              (setq result (strcat result (cdr (assoc 1 ed)))))
            (setq e (entnext e)))))))
  result)

;; Create a KIND ("radius" | "diameter") dimension of the given radius under
;; DIMPOST = POST, read the drawn text, erase it, return the drawn text.
;; DIMPOST is restored.
;;
;; Driven through the DIMRADIUS / DIMDIAMETER COMMAND, not vla-AddDim*: the
;; command honours the DIMPOST system-variable override (the path a user's
;; DIMPOST actually travels), whereas vla-AddDimRadial composes from the named
;; dimstyle and ignores a sysvar override -- measured 2026-12-21, every vla case
;; came back "R12,5" whatever DIMPOST was. The circle is made with entmakex and
;; selected by a point ON it (an ename is not accepted at "Select arc or
;; circle:"); this needs a real viewport, so it runs under full acad / BricsCAD,
;; not headless accoreconsole.
(defun dimpost--one (kind radius post / save circ onpt locpt dim txt)
  (setq save (getvar "DIMPOST"))
  (setvar "DIMPOST" post)
  (setq circ (entmakex (list (cons 0 "CIRCLE")
                             (cons 10 (list 0.0 0.0 0.0))
                             (cons 40 radius))))
  (setq onpt  (list radius 0.0 0.0))
  (setq locpt (list (* 3.0 radius) 0.0 0.0))
  ;; Feed the selection as an (ename pick-point) pair: accepted at the "Select
  ;; arc or circle:" prompt, it names the object directly, so it needs no
  ;; on-screen pick and works headless and view-independently (a bare point
  ;; pick is screen/zoom-dependent; a bare ename is not accepted there).
  (if (= kind "radius")
    (command "_.DIMRADIUS" (list circ onpt) locpt)
    (command "_.DIMDIAMETER" (list circ onpt) locpt))
  (setq dim (entlast))
  (if (and dim (= "DIMENSION" (cdr (assoc 0 (entget dim)))))
    (progn
      (setq txt (dimpost--block-text dim))
      (vl-catch-all-apply (function (lambda () (entdel dim))) '()))
    (setq txt "(no-dim)"))
  (if circ (vl-catch-all-apply (function (lambda () (entdel circ))) '()))
  (setvar "DIMPOST" save)
  txt)

(defun cad-probe-run-dimpost-radial-probes (/ dlu ddec dzin dsep)
  (vl-load-com)
  ;; Pin a deterministic linear format: decimal, 1 place, no zero suppression,
  ;; "." separator. Restored at the end.
  (setq dlu  (getvar "DIMLUNIT"))
  (setq ddec (getvar "DIMDEC"))
  (setq dzin (getvar "DIMZIN"))
  (setq dsep (getvar "DIMDSEP"))
  (vl-catch-all-apply (function (lambda () (setvar "DIMLUNIT" 2))) '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDEC" 1)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" 0)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDSEP" 46))) '())

  ;; Radius: automatic "R" prefix.
  (cad-probe-capture "dimpost-radial" "radius DIMPOST \"\""
    (function (lambda () (dimpost--one "radius" 12.5 ""))))
  (cad-probe-capture "dimpost-radial" "radius DIMPOST \"mm\""
    (function (lambda () (dimpost--one "radius" 12.5 "mm"))))
  (cad-probe-capture "dimpost-radial" "radius DIMPOST \"<>\""
    (function (lambda () (dimpost--one "radius" 12.5 "<>"))))
  (cad-probe-capture "dimpost-radial" "radius DIMPOST \"[<>]\""
    (function (lambda () (dimpost--one "radius" 12.5 "[<>]"))))
  (cad-probe-capture "dimpost-radial" "radius DIMPOST \"pre<>post\""
    (function (lambda () (dimpost--one "radius" 12.5 "pre<>post"))))

  ;; Diameter: automatic diameter-glyph (%%c) prefix.
  (cad-probe-capture "dimpost-radial" "diameter DIMPOST \"\""
    (function (lambda () (dimpost--one "diameter" 12.5 ""))))
  (cad-probe-capture "dimpost-radial" "diameter DIMPOST \"mm\""
    (function (lambda () (dimpost--one "diameter" 12.5 "mm"))))
  (cad-probe-capture "dimpost-radial" "diameter DIMPOST \"[<>]\""
    (function (lambda () (dimpost--one "diameter" 12.5 "[<>]"))))

  (vl-catch-all-apply (function (lambda () (setvar "DIMLUNIT" dlu)))  '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDEC" ddec)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMZIN" dzin)))   '())
  (vl-catch-all-apply (function (lambda () (setvar "DIMDSEP" dsep)))  '())
  (princ))

(princ)
