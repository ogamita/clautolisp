;;;; defunq-alias-optkw-probe.lsp -- BricsCAD/AutoCAD measurements for three
;;;; clautolisp issues: defun-q-function-is-a-list (the DEFUN-Q part),
;;;; deferred-aliases-more-locales item 3 (keyboard aliases as COMMAND names)
;;;; and cadtui-locale-option-keywords (each command's first prompt, read from
;;;; the LOGFILE).
;;;;
;;;; Run it in a CAD with a drawing open, after setting:
;;;;   okw-result-file  the file every record line is appended to
;;;;   okw-run-dir      a directory (ending in a separator) for the logs
;;;;   okw-commands     optional: the command list (default below)
;;;; e.g. from a script given to bricscad.exe /b. Records: ENGINE, CASE,
;;;; GETCNAME, ALIAS, TRY / BEGIN / LOG / END per command, DONE. BricsCAD
;;;; appends every command to one log, so the last block holds the whole
;;;; transcript: each ": _CMD" line is followed by that command's prompt.
;;;; COMMAND is a special form on BricsCAD (APPLY of it is "bad argument
;;;; type"): every command is run by EVAL of a built (command ...) form.
;;;; Used 2026-12-13 on BricsCAD V27.1.07 en_US and V27.1.05 fr_FR.

;; Commands whose options show at the first prompt (or after "?").
;; No dialog-prone commands; each is cancelled after its first prompt.
(if (not okw-commands)
  (setq okw-commands
  '(("_LINE") ("_PLINE") ("_ARC") ("_CIRCLE") ("_ELLIPSE") ("_XLINE") ("_SPLINE")
    ("_RECTANG") ("_POLYGON" "5") ("_DONUT") ("_REVCLOUD") ("_MLINE") ("_TEXT")
    ("_OFFSET") ("_TRIM") ("_EXTEND") ("_FILLET") ("_CHAMFER") ("_MIRROR")
    ("_ROTATE") ("_SCALE") ("_BREAK") ("_LENGTHEN") ("_MOVE") ("_COPY") ("_STRETCH")
    ("_ERASE") ("_EXPLODE") ("_JOIN") ("_PEDIT") ("_DIVIDE") ("_MEASURE")
    ("_ZOOM") ("_DIST") ("_AREA") ("_UCS") ("_UNDO") ("_SNAP") ("_GRID") ("_LIMITS")
    ("_-LAYER") ("_-OSNAP") ("_-VIEW") ("_-PURGE") ("_-INSERT") ("_-LINETYPE")
    ("_-STYLE") ("_-DIMSTYLE") ("_LAYOUT") ("_-VPORTS") ("_-HATCH") ("_DIMLINEAR")
    ("_BOX") ("_CYLINDER") ("_SPHERE") ("_CONE") ("_WEDGE") ("_TORUS")
    ("_WIPEOUT") ("_-BLOCK") ("_REGEN")
    ;; "?" at the first prompt: BricsCAD's hidden "select options (?)" list
    ("_TRIM" "?") ("_MOVE" "?") ("_ROTATE" "?") ("_BREAK" "?") ("_FILLET" "?"))))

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
(okw-out "PART\tdefun-q")
(defun-q dq (a / b) (setq b 1) (+ a b))
(defun-q dq0 () 1)
(defun dn (a) a)
(okw-case "(type dq)" (function (lambda () (type dq))))
(okw-case "(vl-prin1-to-string dq)" (function (lambda () (vl-prin1-to-string dq))))
(okw-case "(vl-prin1-to-string dq0)" (function (lambda () (vl-prin1-to-string dq0))))
(okw-case "(car dq)" (function (lambda () (car dq))))
(okw-case "(cdr dq)" (function (lambda () (cdr dq))))
(okw-case "(length dq)" (function (lambda () (length dq))))
(okw-case "(dq 2)" (function (lambda () (dq 2))))
(okw-case "(dq0)" (function (lambda () (dq0))))
(okw-case "(apply dq '(5))" (function (lambda () (apply dq '(5)))))
(okw-case "(apply 'dq '(5))" (function (lambda () (apply 'dq '(5)))))
(okw-case "(mapcar 'dq '(1 2))" (function (lambda () (mapcar 'dq '(1 2)))))
(okw-case "(mapcar dq '(1 2))" (function (lambda () (mapcar dq '(1 2)))))
(okw-case "(defun-q-list-ref 'dq)" (function (lambda () (defun-q-list-ref 'dq))))
(okw-case "(eq (defun-q-list-ref 'dq) dq)" (function (lambda () (eq (defun-q-list-ref 'dq) dq))))
(okw-case "(equal (defun-q-list-ref 'dq) dq)" (function (lambda () (equal (defun-q-list-ref 'dq) dq))))
(okw-case "(defun-q-list-ref 'dn)" (function (lambda () (defun-q-list-ref 'dn))))
(okw-case "(defun-q-list-ref 'car)" (function (lambda () (defun-q-list-ref 'car))))
(okw-case "(defun-q-list-ref 'undefined-okw)" (function (lambda () (defun-q-list-ref 'undefined-okw))))
(okw-case "(defun-q-list-set 'dq2 '((x) (* x 2)))" (function (lambda () (defun-q-list-set 'dq2 '((x) (* x 2))))))
(okw-case "(type dq2)" (function (lambda () (type dq2))))
(okw-case "(vl-prin1-to-string dq2)" (function (lambda () (vl-prin1-to-string dq2))))
(okw-case "(dq2 3)" (function (lambda () (dq2 3))))
(okw-case "(defun-q-list-set 'dq3 '((/ v) (setq v 7) v))" (function (lambda () (defun-q-list-set 'dq3 '((/ v) (setq v 7) v)))))
(okw-case "(dq3)" (function (lambda () (dq3))))
(okw-case "(setq dl '((x) (* x 3)))" (function (lambda () (setq dl '((x) (* x 3))))))
(okw-case "(dl 4)" (function (lambda () (dl 4))))
(okw-case "(setq l2 (list '(y) '(+ y 100)))" (function (lambda () (setq l2 (list '(y) '(+ y 100))))))
(okw-case "(l2 1)" (function (lambda () (l2 1))))
(okw-case "(eval '(l2 1))" (function (lambda () (eval '(l2 1)))))
(okw-case "(apply '((x) (* x 10)) '(2))" (function (lambda () (apply '((x) (* x 10)) '(2)))))
(okw-case "(eval (read \"(((x) (* x 2)) 3)\"))" (function (lambda () (eval (read "(((x) (* x 2)) 3)")))))
(okw-case "(eval (read \"((quote ((x) (* x 2))) 3)\"))" (function (lambda () (eval (read "((quote ((x) (* x 2))) 3)")))))
(okw-case "(setq dq4 '((a b) (list b a)))" (function (lambda () (setq dq4 '((a b) (list b a))))))
(okw-case "(dq4 1 2)" (function (lambda () (dq4 1 2))))
(okw-case "(dq4 1)" (function (lambda () (dq4 1))))
(okw-case "(setq dq5 '(nil 42))" (function (lambda () (setq dq5 '(nil 42)))))
(okw-case "(dq5)" (function (lambda () (dq5))))
(okw-case "(setq dq6 '(5 6))" (function (lambda () (setq dq6 '(5 6)))))
(okw-case "(dq6)" (function (lambda () (dq6))))
(okw-case "(setq dq (append dq '((* 100 a))))" (function (lambda () (setq dq (append dq '((* 100 a)))))))
(okw-case "(dq 2) after append" (function (lambda () (dq 2))))
(okw-case "(type (defun-q-list-ref 'dq))" (function (lambda () (type (defun-q-list-ref 'dq)))))
(okw-case "(vl-symbol-value 'dq)" (function (lambda () (vl-symbol-value 'dq))))
(okw-case "(defun-q dq7 (x) x)" (function (lambda () (eval (read "(defun-q dq7 (x) x)")))))
(okw-case "(type (defun-q dq8 () 1))" (function (lambda () (type (eval (read "(defun-q dq8 () 1)"))))))
(okw-case "(dq 1 2) too many" (function (lambda () (dq 1 2))))
(okw-case "(dq) too few" (function (lambda () (dq))))

;;; ---------------------------------------------------------------- aliases
(okw-out "PART\taliases")
(defun okw-cancel ( / n)
  (setq n 0)
  (while (and (< n 6) (numberp (okw-getvar "CMDACTIVE")) (< 0 (okw-getvar "CMDACTIVE")))
    (vl-catch-all-apply (function (lambda () (command))))
    (setq n (1+ n))))

(defun okw-alias (label caller name pts / before after r)
  (setq before (entlast))
  (setq r (vl-catch-all-apply (function (lambda () (eval (cons caller (cons name (mapcar (function (lambda (x) (list 'quote x))) pts))))))))
  (okw-cancel)
  (setq after (entlast))
  (okw-out (strcat "ALIAS\t" label "\t" (okw-show r)
                   "\tCREATED " (if (and after (not (eq before after)))
                                  (vl-prin1-to-string (cdr (assoc 0 (entget after))))
                                  "NIL"))))

(foreach n '("L" "_L" "LINE" "_LINE" "LIGNE" "_LIGNE" "LI" "PL" "_PL")
  (okw-out (strcat "GETCNAME\t" n "\t" (okw-show (vl-catch-all-apply 'getcname (list n))))))
(okw-alias "command L"      'command "L"      '((0 0 0) (10 0 0) ""))
(okw-alias "command _L"     'command "_L"     '((0 5 0) (10 5 0) ""))
(okw-alias "command ._L"    'command "._L"    '((0 7 0) (10 7 0) ""))
(okw-alias "command LINE"   'command "LINE"   '((0 10 0) (10 10 0) ""))
(okw-alias "command LIGNE"  'command "LIGNE"  '((0 12 0) (10 12 0) ""))
(okw-alias "command-s L"    'command-s "L"     '((0 15 0) (10 15 0) ""))
(okw-alias "command-s _L"   'command-s "_L"    '((0 17 0) (10 17 0) ""))
(okw-alias "vl-cmdf L"      'vl-cmdf "L"      '((0 20 0) (10 20 0) ""))
(okw-alias "vl-cmdf _L"     'vl-cmdf "_L"     '((0 22 0) (10 22 0) ""))
(okw-alias "command C"      'command "C"      '((50 0 0) 5))
(okw-alias "command _C"     'command "_C"     '((70 0 0) 5))
(okw-alias "command CE"     'command "CE"     '((90 0 0) 5))
(okw-alias "command REC"    'command "REC"    '((0 50 0) (10 60 0)))
(okw-alias "command _REC"   'command "_REC"   '((20 50 0) (30 60 0)))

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
  (okw-cmd (car c) c))
;; flush: BricsCAD writes a command's prompt into the NEXT command's log
(okw-cmd "_REDRAW" '("_REDRAW"))
(okw-cmd "_REDRAW" '("_REDRAW"))
(okw-out "DONE")
