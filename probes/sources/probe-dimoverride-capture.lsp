;;;; probes/sources/probe-dimoverride-capture.lsp
;;;;
;;;; Automatic draw-time dimension style-override capture: when a dimension is
;;;; drawn while a DIM* variable differs from the value stored in its CURRENT
;;;; (saved) dimension style, does the product record that difference on the
;;;; dimension as DSTYLE XData -- and with what structure?
;;;;
;;;; This settles the premise of clautolisp's automatic-capture feature
;;;; (clautolisp 2.5.272, deferred-dimstyle-command): %capture-dimension-entity
;;;; writes, at the single dimension-create choke point, the scalar DIM* vars
;;;; that differ from the current named style's STORED values, as the ACAD
;;;; application's "DSTYLE" XData group:
;;;;   (-3 ("ACAD" (1000 . "DSTYLE") (1002 . "{")
;;;;               (1070 . var-code) (1040|1070 . value) ... (1002 . "}")))
;;;; The feature assumes AutoCAD does exactly this; this probe confirms it on
;;;; AutoCAD and measures whether BricsCAD matches (dialect-divergence taxonomy:
;;;; a difference is recorded, not assumed).
;;;;
;;;; Method -- fair across engines. Both AutoCAD/BricsCAD (whose default
;;;; Standard style carries real stored DIM* values) and clautolisp (whose bare
;;;; Standard record stores no DIM* values) first SAVE the current variables ONCE
;;;; into a fresh named style via the command-line -DIMSTYLE, so both share the
;;;; same stored baseline. Each scenario then only changes a var and draws, so the
;;;; measurement is purely "does drawing capture the diff?", not an artifact of a
;;;; different stored baseline. The save is done ONCE (not per scenario): re-saving
;;;; an existing name triggers a "Redefine? [Yes/No]" prompt in AutoCAD/BricsCAD
;;;; -- which clautolisp's DIMSTYLE Save does not -- and an unanswered prompt would
;;;; swallow the following command tokens.
;;;;
;;;; A DIMLINEAR between two explicit points needs no object selection, so this
;;;; runs under accoreconsole (AutoCAD headless), BricsCAD -B batch and clautolisp
;;;; alike. The captured VALUE of each case is the dimension's raw ACAD XData
;;;; groups (or nil), so the runner records the exact structure for every product
;;;; and the diff is byte-for-byte.
;;;;
;;;; Portability: no reliance on `or' returning a value (BricsCAD V26 quirk);
;;;; every risky call is guarded by vl-catch-all-apply.

;; The ACAD XData groups carried by DIM (the (1000 . "DSTYLE") ... list), or nil.
(defun dimov--acad-xdata (dim / ed app)
  (setq ed (vl-catch-all-apply (function (lambda () (entget dim '("ACAD")))) '()))
  (if (vl-catch-all-error-p ed)
    nil
    (progn
      (setq app (cdr (assoc -3 ed)))
      (if app (cdr (assoc "ACAD" app)) nil))))

;; Save the current DIM* vars into a fresh style NAME via -DIMSTYLE Save (the
;; command-line form; the bare DIMSTYLE opens a dialog in AutoCAD/BricsCAD). NAME
;; must be NEW, so no redefine prompt. Sets NAME current on all three engines.
;; Called ONCE per run (see the header): re-saving an existing name would stall
;; on a Redefine? prompt in AutoCAD/BricsCAD.
(defun dimov--save-style (name)
  (vl-catch-all-apply
    (function (lambda () (command "_.-DIMSTYLE" "_S" name)))
    '()))

;; Draw a DIMLINEAR between two explicit points at a dimension-line location and
;; return the created DIMENSION ename (or nil).
(defun dimov--draw-linear (/ dim)
  (vl-catch-all-apply
    (function (lambda ()
      (command "_.DIMLINEAR"
               (list 0.0 0.0 0.0) (list 10.0 0.0 0.0) (list 5.0 3.0 0.0))))
    '())
  (setq dim (entlast))
  (if (and dim (= "DIMENSION" (cdr (assoc 0 (entget dim))))) dim nil))

;; One scenario (the style is already saved and current -- see the run function):
;; optionally set CHANGEVAR to NEWVAL (CHANGEVAR nil = baseline, no change), draw a
;; DIMLINEAR, read its ACAD XData, erase the dimension and restore CHANGEVAR.
;; Returns the XData groups (or nil when the product captured nothing).
(defun dimov--scenario (changevar newval / save dim xd)
  (if changevar
    (progn
      (setq save (vl-catch-all-apply
                   (function (lambda () (getvar changevar))) '()))
      (vl-catch-all-apply
        (function (lambda () (setvar changevar newval))) '())))
  (setq dim (dimov--draw-linear))
  (if dim
    (progn
      (setq xd (dimov--acad-xdata dim))
      (vl-catch-all-apply (function (lambda () (entdel dim))) '()))
    (setq xd "(no-dim)"))
  (if changevar
    (vl-catch-all-apply
      (function (lambda () (setvar changevar save))) '()))
  xd)

(defun cad-probe-run-dimoverride-capture-probes ()
  (vl-load-com)
  ;; Save the current DIM* vars ONCE into a fresh style and make it current, so
  ;; every scenario shares the same stored baseline (and no scenario re-saves).
  (dimov--save-style "PROBEDOV")
  ;; Baseline: draw under PROBE with NO var change -> the product should capture
  ;; nothing (no DSTYLE XData). A non-nil result here means the product writes
  ;; DSTYLE even with no override, which itself is a finding.
  (cad-probe-capture "dimoverride-capture" "baseline: PROBE saved, no var change"
    (function (lambda () (dimov--scenario nil nil))))

  ;; Real-valued var (DIMTXT, DXF code 140): change it, then draw. AutoCAD's
  ;; documented behaviour writes (1070 . 140) (1040 . 0.75) inside the DSTYLE {...}.
  (cad-probe-capture "dimoverride-capture" "DIMTXT changed to 0.75 (real, code 140)"
    (function (lambda () (dimov--scenario "DIMTXT" 0.75))))

  ;; Integer-valued var (DIMCLRD, DXF code 176): change it, then draw. AutoCAD
  ;; writes (1070 . 176) (1070 . 1) inside the DSTYLE {...}.
  (cad-probe-capture "dimoverride-capture" "DIMCLRD changed to 1 (int, code 176)"
    (function (lambda () (dimov--scenario "DIMCLRD" 1))))

  (princ))

(princ)
