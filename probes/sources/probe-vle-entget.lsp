;;; probe-vle-entget.lsp -- vle-entget / vle-entgetold / vle-getgeomextents
;;; (deferred-vle-entget-and-getgeomextents-stubs, 2026-12-10).
;;;
;;; BricsCAD V27's vle-entget takes two arguments, an integer first; this
;;; measures what it returns, and the boxes vle-getgeomextents and
;;; vle-getboundingbox give per entity kind.
;;;
;;; Optional: set PE-FILE to an open write stream before loading; each line
;;; also goes to the command line.

(if (not (boundp 'pe-file)) (setq pe-file nil))

(defun pe-emit (line)
  (if pe-file (write-line line pe-file))
  (princ line) (terpri))

(defun pe-show (v)
  (if (vl-catch-all-error-p v)
      (strcat "ERROR: " (vl-catch-all-error-message v))
      (strcat (vl-prin1-to-string v) " [" (vl-prin1-to-string (type v)) "]")))

(defun pe-case (label text)
  (pe-emit (strcat "PROBE-VLEENTGET " label " | " text " => "
                   (pe-show (vl-catch-all-apply 'eval (list (read text)))))))

(pe-emit (strcat "PROBE-VLEENTGET BEGIN " (getvar "ACADVER") " " (vl-prin1-to-string (getvar "_VERNUM"))))

(setq pe-line (entmakex '((0 . "LINE") (8 . "0") (10 1.0 2.0 0.0) (11 11.0 7.0 0.0))))
(setq pe-circle (entmakex '((0 . "CIRCLE") (8 . "0") (10 5.0 5.0 0.0) (40 . 2.0))))
(setq pe-tilted (entmakex '((0 . "CIRCLE") (8 . "0") (10 0.0 0.0 0.0) (40 . 1.0) (210 0.0 1.0 0.0))))
(setq pe-arc (entmakex '((0 . "ARC") (8 . "0") (10 0.0 0.0 0.0) (40 . 1.0) (50 . 0.0) (51 . 1.5707963267949))))
(setq pe-text (entmakex '((0 . "TEXT") (8 . "0") (10 0.0 0.0 0.0) (40 . 1.0) (1 . "AB"))))
(setq pe-lwpoly (entmakex '((0 . "LWPOLYLINE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbPolyline")
                            (90 . 3) (70 . 0) (10 0.0 0.0) (10 4.0 0.0) (42 . 1.0) (10 4.0 3.0))))
(setq pe-point (entmakex '((0 . "POINT") (8 . "0") (10 3.0 4.0 5.0))))
(setq pe-ellipse (entmakex '((0 . "ELLIPSE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbEllipse")
                             (10 0.0 0.0 0.0) (11 4.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5)
                             (41 . 0.0) (42 . 6.28318530717959))))
(entmake '((0 . "BLOCK") (2 . "PEBLK") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 2.0 1.0 0.0)))
(entmake '((0 . "ENDBLK")))
(setq pe-insert (entmakex '((0 . "INSERT") (8 . "0") (2 . "PEBLK") (10 10.0 10.0 0.0)
                            (41 . 2.0) (42 . 2.0) (43 . 1.0) (50 . 0.0))))

;; --- vle-entget ------------------------------------------------------------
(foreach text '("(vle-entget 8 pe-line)" "(vle-entget 0 pe-line)" "(vle-entget -1 pe-line)"
                "(vle-entget 5 pe-line)" "(vle-entget 10 pe-line)" "(vle-entget 11 pe-line)"
                "(vle-entget 62 pe-line)" "(vle-entget 999 pe-line)" "(vle-entget 210 pe-line)"
                "(vle-entget 40 pe-circle)" "(vle-entget 210 pe-tilted)" "(vle-entget 10 pe-tilted)"
                "(vle-entget 1 pe-text)" "(vle-entget 10 pe-lwpoly)" "(vle-entget 42 pe-lwpoly)"
                "(vle-entget 90 pe-lwpoly)" "(vle-entget 100 pe-lwpoly)" "(vle-entget 330 pe-line)"
                "(vle-entget 2 pe-insert)"
                "(vle-entget 8 nil)" "(vle-entget nil pe-line)" "(vle-entget \"8\" pe-line)"
                "(vle-entget 8.0 pe-line)" "(vle-entget '(8 10) pe-line)"
                "(vle-entget 8 (vlax-ename->vla-object pe-line))" "(vle-entget pe-line 8)"
                "(vle-entget 8 pe-line '(\"*\"))")
  (pe-case "entget" text))
(foreach text '("(vle-entgetold 8 pe-line)" "(vle-entgetold 10 pe-lwpoly)"
                "(vle-entgetold 999 pe-line)" "(vle-entgetold 8 nil)")
  (pe-case "entgetold" text))
(entdel pe-circle)
(pe-case "entget deleted" "(vle-entget 40 pe-circle)")
(entdel pe-circle)

;; --- boxes -------------------------------------------------------------------
(foreach sym '(pe-line pe-circle pe-tilted pe-arc pe-text pe-lwpoly pe-point pe-ellipse pe-insert)
  (pe-case (strcat "geomextents " (vl-symbol-name sym))
           (strcat "(vle-getgeomextents " (vl-symbol-name sym) ")"))
  (pe-case (strcat "boundingbox " (vl-symbol-name sym))
           (strcat "(vle-getboundingbox " (vl-symbol-name sym) ")")))
(foreach text '("(vle-getgeomextents nil)" "(vle-getgeomextents (vlax-ename->vla-object pe-line))"
                "(vle-getgeomextents \"x\")" "(vle-getgeomextents)")
  (pe-case "geomextents" text))
(pe-emit "PROBE-VLEENTGET END")
