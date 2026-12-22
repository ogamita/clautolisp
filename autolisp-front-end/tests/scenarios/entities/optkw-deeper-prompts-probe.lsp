;;;; optkw-deeper-prompts-probe.lsp -- the options a command offers AFTER its
;;;; first answers (cadtui-locale-option-keywords), read from the LOGFILE.
;;;; The first prompts are defunq-alias-optkw-probe.lsp's.
;;;;
;;;; Set okw-result-file (an absolute path) and load it in an EMPTY drawing:
;;;; it makes the few entities its commands pick. No dialog, nothing saved.
;;;; Records: TRY / BEGIN / LOG / END per input list, then DONE. BricsCAD puts
;;;; a command's last prompt in the next command's log: scripts/
;;;; optkw-deeper-pair.py joins them. AutoCAD (accoreconsole too) does not.
;;;; Used 2026-12-22: AutoCAD 2022 fr, BricsCAD V27.1.07 en_US, V27.1.05 fr_FR.

(setq okw-run-dir (vl-string-translate "/" "\\" (substr okw-result-file 1 (- (strlen okw-result-file) 11))))
(vl-mkdir (strcat okw-run-dir "logs"))
;; targets for the commands that want an object
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 0.0 10.0 0.0)))
(entmake '((0 . "CIRCLE") (10 30.0 30.0 0.0) (40 . 5.0)))
(entmake '((0 . "LWPOLYLINE") (100 . "AcDbEntity") (100 . "AcDbPolyline") (90 . 3) (70 . 0) (10 50.0 0.0) (10 60.0 0.0) (10 60.0 10.0)))
(setq okw-commands
 '(("_LINE" "0,0") ("_LINE" "0,0" "1,0" "1,1")
   ("_PLINE" "0,0") ("_PLINE" "0,0" "1,0") ("_PLINE" "0,0" "1,0" "_A")
   ("_ARC" "0,0") ("_ARC" "_C" "0,0" "1,0")
   ("_CIRCLE" "0,0") ("_ELLIPSE" "0,0" "5,0") ("_ELLIPSE" "_A") ("_XLINE" "_A") ("_XLINE" "_O")
   ("_SPLINE" "0,0") ("_SPLINE" "0,0" "1,1") ("_SPLINE" "0,0" "1,1" "2,0")
   ("_RECTANG" "0,0") ("_POLYGON" "5" "0,0") ("_REVCLOUD" "_A")
   ("_MLINE" "0,0" "1,0") ("_MLINE" "_J") ("_TEXT" "_J")
   ("_OFFSET" "1") ("_OFFSET" "1" "5,0") ("_OFFSET" "_L")
   ("_TRIM" "") ("_EXTEND" "") ("_FILLET" "_T") ("_CHAMFER" "_E") ("_CHAMFER" "_T")
   ("_COPY" "5,0" "") ("_COPY" "5,0" "" "0,0" "1,1") ("_COPY" "5,0" "" "_O")
   ("_MOVE" "5,0" "") ("_ROTATE" "5,0" "" "0,0") ("_SCALE" "5,0" "" "0,0")
   ("_MIRROR" "5,0" "" "0,0" "0,1") ("_STRETCH" "_C" "-1,-1" "11,1" "")
   ("_BREAK" "5,0") ("_LENGTHEN" "_DE") ("_LENGTHEN" "_DY")
   ("_PEDIT" "55,0") ("_PEDIT" "55,0" "_E") ("_DIVIDE" "5,0") ("_MEASURE" "5,0")
   ("_AREA" "0,0" "1,0") ("_AREA" "_A") ("_DIST" "0,0") ("_UCS" "0,0")
   ("_-LAYER" "_C" "1") ("_-VIEW" "_S") ("_-DIMSTYLE" "_R")
   ("_DIMLINEAR" "0,0" "10,0") ("_BOX" "0,0,0") ("_BOX" "0,0,0" "1,1,0")
   ("_CYLINDER" "0,0" "1") ("_CONE" "0,0" "1") ("_WEDGE" "0,0")
   ("_-ARRAY" "5,0" "") ("_3DPOLY" "0,0" "1,0" "1,1") ("_LEADER" "0,0" "1,1")
   ("_LEADER" "0,0" "1,1" "") ("_-MTEXT" "0,0") ("_XLINE" "_B" "0,0") ("_-HATCH" "_P" "_S")))
(defun okw-out (s / f)
  (setq f (open okw-result-file "a"))
  (write-line s f)
  (close f))

(defun okw-show (v)
  (if (vl-catch-all-error-p v)
    (strcat "ERROR " (vl-prin1-to-string (vl-catch-all-error-message v)))
    (strcat "VALUE " (vl-prin1-to-string v))))

(defun okw-case (label thunk)
  (okw-out (strcat "CASE\t" label "\t" (okw-show (vl-catch-all-apply thunk nil)))))

(defun okw-getvar (name / v)
  (setq v (vl-catch-all-apply 'getvar (list name)))
  (if (vl-catch-all-error-p v) nil v))

(okw-out (strcat "ENGINE\t" (vl-princ-to-string (okw-getvar "PROGRAM"))
                 "\t" (vl-princ-to-string (okw-getvar "ACADVER"))
                 "\t" (vl-princ-to-string (okw-getvar "_VERNUM"))
                 "\t" (vl-princ-to-string (okw-getvar "LOCALE"))))

;;; ---------------------------------------------------------------- DEFUN-Q
(defun okw-cancel ( / n)
  (setq n 0)
  (while (and (< n 6) (numberp (okw-getvar "CMDACTIVE")) (< 0 (okw-getvar "CMDACTIVE")))
    (vl-catch-all-apply (function (lambda () (command))))
    (setq n (1+ n))))

;;; ---------------------------------------------------------------- option keywords
(okw-out "PART\toptkw")
(vl-catch-all-apply 'setvar (list "CMDECHO" 1))

(defun okw-read-lines (path / f line acc)
  (if (and path (/= path "") (findfile path))
    (progn
      (setq f (open path "r"))
      (while (setq line (read-line f)) (setq acc (cons line acc)))
      (close f)
      (reverse acc))))

(defun okw-log-file ( / file)
  (setq file (okw-getvar "LOGFILENAME"))
  (cond ((null file) nil)
        ((findfile file) file)
        (t (strcat (okw-getvar "LOGFILEPATH") file))))

(setq okw-seq 0)
(defun okw-cmd (label inputs / dir lines)
  (okw-out (strcat "TRY\t" label))
  (setq okw-seq (1+ okw-seq)
        dir (strcat okw-run-dir "logs\\" (itoa okw-seq)))
  (vl-catch-all-apply 'vl-mkdir (list dir))
  (vl-catch-all-apply 'setvar (list "LOGFILEMODE" 0))
  (vl-catch-all-apply 'setvar (list "LOGFILEPATH" dir))
  (vl-catch-all-apply 'setvar (list "LOGFILEMODE" 1))
  (vl-catch-all-apply (function (lambda () (eval (cons 'command inputs)))))
  (okw-cancel)
  (vl-catch-all-apply 'setvar (list "LOGFILEMODE" 0))
  (setq lines (okw-read-lines (okw-log-file)))
  (okw-out (strcat "BEGIN\t" label))
  (foreach l lines (okw-out (strcat "LOG\t" l)))
  (okw-out (strcat "END\t" label)))

(foreach c okw-commands
  (okw-cmd (vl-prin1-to-string c) c))
;; flush: BricsCAD writes a command's prompt into the NEXT command's log
(okw-cmd "_REDRAW" '("_REDRAW"))
(okw-cmd "_REDRAW" '("_REDRAW"))
(okw-out "DONE")
