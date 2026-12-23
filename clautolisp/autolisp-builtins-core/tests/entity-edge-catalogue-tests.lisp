;;;; -*- mode:lisp; coding:utf-8 -*-
(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-error-catalogue-geometry-entities: the rows where AutoCAD 2022
;;;; and BricsCAD V25 / V26 both signal and clautolisp did not (error
;;;; catalogue cases 281, 288, 295, 322, 325), under every dialect.
;;;; Uses %EDGE-RUN (numeric-edge-catalogue-tests.lisp) and
;;;; %EDGE-ERROR-MESSAGE (list-edge-catalogue-tests.lisp).

(defun %entity-edge-check (source expected)
  (dolist (dialect +list-edge-dialects+)
    (let ((message (%edge-error-message dialect source)))
      (is (and message (search expected message))
          "~S ~A: ~S" dialect source message))))

(test entnext-of-nil-is-a-bad-argument
  ;; case 288; (entnext) with no argument is not an error
  (%entity-edge-check "(entnext nil)" "ENTNEXT expects an ENAME")
  (dolist (dialect +list-edge-dialects+)
    (let ((message (%edge-error-message dialect "(entnext)")))
      (is (not (and message (search "ENTNEXT expects an ENAME" message)))
          "~S (entnext): ~S" dialect message))))

(test textbox-of-nil-is-an-error
  ;; case 281
  (%entity-edge-check "(textbox nil)" "TEXTBOX expects an entity definition list"))

(test entmake-refuses-a-group-with-no-value
  ;; case 295
  (%entity-edge-check
   "(entmakex (list '(0 . \"LINE\") (cons 10 nil) '(11 5.0 5.0 0.0)))"
   "ENTMAKEX: invalid DXF group (10).")
  (%entity-edge-check
   "(entmake (list '(0 . \"LINE\") (cons 10 nil) '(11 5.0 5.0 0.0)))"
   "ENTMAKE: invalid DXF group (10)."))

(test table-walkers-refuse-an-unknown-table-name
  ;; cases 322, 325
  (%entity-edge-check "(tblsearch \"BOGUS\" \"0\")" "TBLSEARCH: invalid table name \"BOGUS\".")
  (%entity-edge-check "(tblnext \"BOGUS\")" "TBLNEXT: invalid table name \"BOGUS\".")
  ;; the nine symbol tables, in any case, pass the check
  (dolist (dialect +list-edge-dialects+)
    (dolist (kind '("LAYER" "ltype" "View" "STYLE" "BLOCK" "UCS" "APPID" "DIMSTYLE" "VPORT"))
      (let ((message (%edge-error-message dialect (format nil "(tblnext ~S)" kind))))
        (is (not (and message (search "invalid table name" message)))
            "~S ~A: ~S" dialect kind message)))))

;;;; Measured on BricsCAD V27.1.07 en_US and V27.1.05 fr_FR (2026-12-13):
;;;; TEXTBOX's default height is TEXTSIZE (case 282) and ENTMOD returns the
;;;; list it was given (case 305's live counterpart).

(defun %entity-edge-host ()
  "A fresh cador installed as the session host."
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (let ((session (clautolisp.autolisp-runtime:evaluation-context-session
                  (clautolisp.autolisp-runtime:current-evaluation-context)))
        (mock (clautolisp.cador:make-cador)))
    (setf (clautolisp.autolisp-runtime.internal::runtime-session-host session) mock)
    mock))

(test textbox-without-a-height-uses-textsize
  (let ((mock (%entity-edge-host))
        (a (list (cons 1 (make-autolisp-string "a")))))
    (flet ((box (data) (clautolisp.autolisp-builtins-core::builtin-textbox data))
           (near (x y) (< (abs (- x y)) 1d-5)))
      (clautolisp.autolisp-host:host-setvar mock "TEXTSIZE" 2.5d0)
      (let ((b (box a)))
        ;; AutoCAD 2022 / BricsCAD V26 / V27 with TEXTSIZE 2.5
        (is (near 0.126194d0 (first (first b))))
        (is (near 1.794d0 (first (second b))))
        (is (near 1.85198d0 (second (second b)))))
      (clautolisp.autolisp-host:host-setvar mock "TEXTSIZE" 5.0d0)
      (let ((b (box a)))
        (is (near 3.587995d0 (first (second b))))
        (is (near 3.703956d0 (second (second b)))))
      ;; an explicit 40 group wins
      (is (near 0.717599d0
                (first (second (box (append a (list (cons 40 1.0d0))))))))))
  (clautolisp.autolisp-runtime:reset-default-evaluation-context))

(test entmod-returns-the-list-it-was-given
  (let* ((mock (%entity-edge-host))
         (ename (clautolisp.autolisp-builtins-core::builtin-entmakex
                 (list (cons 0 (make-autolisp-string "LINE"))
                       (list 10 0.0d0 0.0d0 0.0d0) (list 11 1.0d0 1.0d0 0.0d0))))
         (data (list (cons -1 ename) (cons 8 (make-autolisp-string "0")))))
    (declare (ignore mock))
    (is (eq data (clautolisp.autolisp-builtins-core::builtin-entmod data))))
  (clautolisp.autolisp-runtime:reset-default-evaluation-context))

;;;; deferred-error-catalogue-system, case 228: VL-ACAD-DEFUN /
;;;; VL-ACAD-UNDEFUN take one argument (BricsCAD V27.1.07 en_US, 2026-12-13).

(test vl-acad-defun-takes-one-name
  (dolist (dialect +list-edge-dialects+)
    (dolist (case '(("(vl-acad-defun 'pcat-unbound-fn)" . t)
                    ("(vl-acad-defun \"pcat-unbound-fn\")" . t)
                    ("(vl-acad-defun nil)" . t)
                    ("(vl-acad-defun 1)" . nil)
                    ("(vl-acad-undefun 'pcat-unbound-fn)" . t)
                    ("(vl-acad-undefun 1)" . nil)))
      (let ((value (%edge-run dialect (car case))))
        (is (eq (cdr case) (and value (not (and (consp value) (eq :error (first value)))) t))
            "~S ~A: ~S" dialect (car case) value)))
    (dolist (source '("(vl-acad-defun 'a 1)" "(vl-acad-defun)" "(vl-acad-undefun 'a 1)"))
      (is (%edge-error-message dialect source) "~S ~A" dialect source))))

;;;; deferred-error-catalogue-command, case 395: a NIL argument to COMMAND /
;;;; COMMAND-S. BricsCAD V27.1.07 en_US (2026-12-13): nothing is drawn, the
;;;; value is nil, COMMAND leaves ERRNO -3 and COMMAND-S leaves it alone;
;;;; AutoCAD 2022 signals an error.

(defun %cador-edge-run (dialect-name source)
  "SOURCE's value under DIALECT-NAME, on a fresh cador host; an AutoLISP
error comes back as (:ERROR message)."
  (reset-autolisp-symbol-table)
  (let ((*error-output* (or *edge-log* (make-broadcast-stream))))
    (let ((value
            (run-autolisp-string
             (format nil "(setq r (vl-catch-all-apply (function (lambda () ~A)) nil))
                          (if (vl-catch-all-error-p r) (list 'error (vl-catch-all-error-message r)) r)"
                     source)
             :setup-fn (lambda (context)
                         (install-core-into context)
                         (setf (clautolisp.autolisp-runtime.internal::runtime-session-host
                                (clautolisp.autolisp-runtime:evaluation-context-session context))
                               (clautolisp.cador:make-cador)))
             :dialect (%test-dialect dialect-name))))
      (if (and (consp value)
               (typep (first value) 'clautolisp.autolisp-runtime:autolisp-symbol)
               (string= "ERROR" (clautolisp.autolisp-runtime:autolisp-symbol-name (first value))))
          (list :error (clautolisp.autolisp-runtime:autolisp-string-value (second value)))
          value))))

(test command-nil-argument-cancels-under-bricscad
  (with-strict-warnings
  (flet ((drawn (dialect form)
           ;; (ERRNO . whether an entity was made), or (:error message)
           (%cador-edge-run
            dialect
            (format nil "(progn (setvar \"ERRNO\" 0) ~A (cons (getvar \"ERRNO\") (if (entlast) 1 0)))"
                    form))))
    (dolist (dialect '(:bricscad-v25 :bricscad-v27))
      (is (equal '(-3 . 0) (drawn dialect "(command \"_LINE\" '(0 0) '(5 5) nil)")) "~S" dialect)
      (is (equal '(0 . 0) (drawn dialect "(command-s \"_LINE\" '(0 0) '(5 5) nil)")) "~S" dialect)
      (is (equal '(0 . 0) (drawn dialect "(command-s \"_LINE\" '(0 0) nil)")) "~S" dialect)
      (is (equal '(0 . 1) (drawn dialect "(command-s \"_LINE\" '(0 0) '(5 5) \"\")")) "~S" dialect))
    (dolist (dialect '(:strict :autocad-2022))
      (let ((value (drawn dialect "(command \"_LINE\" '(0 0) '(5 5) nil)")))
        (is (and (consp value) (eq :error (first value))
                 (search "COMMAND argument must be" (second value)))
            "~S: ~S" dialect value))
      (is (equal '(0 . 1) (drawn dialect "(command \"_LINE\" '(0 0) '(5 5) \"\")")) "~S" dialect)))))

;;;; deferred-error-catalogue-command: a T or symbol argument, and an unknown
;;;; command. BricsCAD V27.1.07 en_US (2026-12-13): (command "_LINE" '(0 0) T)
;;;; and '(0 0) 'FOO return nil, draw nothing, ERRNO 0; (command "_NOSUCHCMD")
;;;; and (command-s "_NOSUCHCMD") return nil, ERRNO -2.

(test command-symbol-argument-and-unknown-command-under-bricscad
  (with-strict-warnings
  (flet ((drawn (dialect form)
           (%cador-edge-run
            dialect
            (format nil "(progn (setvar \"ERRNO\" 0) ~A (cons (getvar \"ERRNO\") (if (entlast) 1 0)))"
                    form))))
    (dolist (dialect '(:bricscad-v25 :bricscad-v27))
      (is (equal '(0 . 0) (drawn dialect "(command \"_LINE\" '(0 0) T)")) "~S" dialect)
      (is (equal '(0 . 0) (drawn dialect "(command \"_LINE\" '(0 0) 'FOO)")) "~S" dialect)
      (is (equal '(-2 . 0) (drawn dialect "(command \"_NOSUCHCMD\")")) "~S" dialect)
      (is (equal '(-2 . 0) (drawn dialect "(command-s \"_NOSUCHCMD\")")) "~S" dialect))
    (dolist (dialect '(:strict :autocad-2022))
      (let ((value (drawn dialect "(command \"_LINE\" '(0 0) T)")))
        (is (and (consp value) (eq :error (first value))
                 (search "COMMAND argument must be" (second value)))
            "~S: ~S" dialect value))
      (is (equal '(0 . 0) (drawn dialect "(command \"_NOSUCHCMD\")")) "~S" dialect)))))

;;;; VL-EXIT-WITH-ERROR outside a VLX, at the top level. AutoCAD 2022 and
;;;; BricsCAD V25 / V27 (probe-error-handler P10; again on V27.1.07 en_US,
;;;; 2026-12-13, Q3 / Q4): *ERROR*, local or global, is not called and the
;;;; evaluation stops there; under VL-CATCH-ALL-APPLY it is an error, with an
;;;; empty message on BricsCAD (Q5).

(test vl-exit-with-error-skips-error-in-every-dialect
  (flet ((vx-run (dialect-name)
           (reset-autolisp-symbol-table)
           (let ((*error-output* (make-broadcast-stream))
                 (*standard-output* (make-broadcast-stream)))
             (run-autolisp-string
              "(setq *error* (lambda (m) (setq vx-hit (list m))))
               (setq vx-before 1)
               (vl-exit-with-error \"message-vx\")
               (setq vx-after 1)"
              :setup-fn (lambda (context) (install-core-into context))
              :dialect (%test-dialect dialect-name)))
           (mapcar (lambda (name)
                     (let ((v (clautolisp.autolisp-runtime:autolisp-symbol-value
                               (clautolisp.autolisp-runtime:intern-autolisp-symbol name))))
                       (if (consp v)
                           (mapcar (lambda (s)
                                     (if (typep s 'clautolisp.autolisp-runtime:autolisp-string)
                                         (clautolisp.autolisp-runtime:autolisp-string-value s)
                                         s))
                                   v)
                           v)))
                   '("VX-BEFORE" "VX-HIT" "VX-AFTER"))))
    ;; every dialect: AutoCAD and BricsCAD agree, clautolisp and lax follow
    (dolist (dialect '(:strict :autocad-2022 :bricscad-v25 :bricscad-v27 :clautolisp :lax))
      (is (equal '(1 nil nil) (vx-run dialect)) "~S" dialect))
    (dolist (dialect '(:bricscad-v25 :bricscad-v27))
      (is (equal '(:error "")
                 (%cador-edge-run dialect "(vl-exit-with-error \"message-vx\")"))
          "~S" dialect))
    ;; with no *ERROR* it is still reported as an AutoLISP error
    (reset-autolisp-symbol-table)
    (is (eq :signalled
            (handler-case
                (let ((*error-output* (make-broadcast-stream)))
                  (run-autolisp-string
                   "(setq *error* nil) (vl-exit-with-error \"m\")"
                   :setup-fn (lambda (context) (install-core-into context))
                   :dialect (clautolisp.autolisp-reader:find-autolisp-dialect :clautolisp))
                  :returned)
              (clautolisp.autolisp-runtime:autolisp-runtime-error () :signalled))))))

;;;; RUN-AUTOLISP-SCRIPT-LINE (--script-line; deferred-error-handler-probe-suite):
;;;; a line runs at the TOP LEVEL, where an uncaught error calls *ERROR*.

(test script-line-runs-at-the-top-level
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (let* ((context (clautolisp.autolisp-runtime:current-evaluation-context))
         (session (clautolisp.autolisp-runtime:evaluation-context-session context)))
    (install-core-into context)
    (setf (clautolisp.autolisp-runtime.internal::runtime-session-host session)
          (clautolisp.cador:make-cador))
    (flet ((line (text)
             (let ((*standard-output* (make-broadcast-stream)))
               (clautolisp.autolisp-runtime:run-autolisp-script-line text context)))
           (value (name)
             (let ((v (clautolisp.autolisp-runtime:autolisp-symbol-value
                       (clautolisp.autolisp-runtime:intern-autolisp-symbol name))))
               (if (typep v 'clautolisp.autolisp-runtime:autolisp-string)
                   (clautolisp.autolisp-runtime:autolisp-string-value v)
                   v))))
      (line "(setq *error* (lambda (msg) (setq sl-global msg)))")
      (line "(defun c:slp1 () (setq sl-before 1) (/ 1 0) (setq sl-after 1))")
      (line "(defun c:slp2 (/ *error*) (defun *error* (msg) (setq sl-local msg)) (strcat \"a\" nil))")
      (line "(defun c:slp3 () (setq sl-ok 3))")
      ;; the global *error* is called, the command stops at the error
      (line "SLP1")
      (is (eql 1 (value "SL-BEFORE")))
      (is (null (value "SL-AFTER")))
      (is (search "zero" (or (value "SL-GLOBAL") "")))
      ;; a local *error* wins; _ and . prefixes are ignored
      (line "._slp2")
      (is (search "STRCAT" (or (value "SL-LOCAL") "")))
      (is (eql 3 (progn (line "slp3") (value "SL-OK"))))
      ;; an expression line, a blank line
      (is (eql 7 (line "  (+ 3 4)  ")))
      (is (null (line "   ")))
      ;; a host command line draws
      (line "_LINE 0,0 5,5 \"\"")
      (is (clautolisp.autolisp-runtime:autolisp-symbol-value
           (clautolisp.autolisp-runtime:intern-autolisp-symbol "SL-OK")))
      (line "(setq sl-type (cdr (assoc 0 (entget (entlast)))))")
      (is (equal "LINE" (value "SL-TYPE")))
      ;; a LISP command takes no further token on its line: the error goes
      ;; to *error* too
      (line "(setq sl-global nil)")
      (line "SLP3 extra")
      (is (search "takes no further input" (or (value "SL-GLOBAL") "")))))
  (clautolisp.autolisp-runtime:reset-default-evaluation-context))

;;; The rows left of 2026-12-23: +EDGE-LINE+ makes a LINE from (0 0) to (10 0),
;;; a TEXT TX and the LINE's object LO, on a fresh cador host.

(defparameter +edge-line+
  "(vl-load-com) (setq l (entmakex '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))
                      tx (entmakex '((0 . \"TEXT\") (10 0.0 0.0 0.0) (40 . 1.0) (1 . \"a\")))
                      lo (vlax-ename->vla-object l)) ")

(defun %edge-line-rows (rows)
  (let ((*edge-runner* '%cador-edge-run))
   (%edge-rows (loop for (source . expected) in rows
                    collect (cons (concatenate 'string +edge-line+ source) expected)))))

(test curves-refuse-an-entity-that-is-no-curve
  ;; cases 378, 382-384: `AcDbCurve 47' on AutoCAD, `Property not available' on
  ;; BricsCAD
  (dolist (operator '("getEndParam" "getArea" "isClosed" "getStartPoint"))
    (%edge-line-rows
     (list (list (format nil "(vlax-curve-~A tx)" operator) :error :error :error))))
  (let ((message (second (%cador-edge-run
                          :autocad-2022
                          (concatenate 'string +edge-line+ "(vlax-curve-getEndParam tx)")))))
    (is (and message (eql 0 (search "VLAX-CURVE-GETENDPARAM expects a curve" message)))
        "~S" message))
  (%edge-line-rows
   '(("(vlax-curve-getEndParam l)" 10d0 10d0 10d0)
     ;; case 376: past the end of a LINE
     ("(vlax-curve-getFirstDeriv l 25.0)" (10d0 0d0 0d0) (10d0 0d0 0d0) (10d0 0d0 0d0)))))

(test an-erased-curve-is-an-error-on-autocad
  ;; case 380
  (let ((result (%cador-edge-run :autocad-2022
                           (concatenate 'string +edge-line+
                                        "(entdel l) (vlax-curve-getEndParam l)"))))
    (is (and (consp result) (eq :error (first result))) "~S" result)))

(test a-layer-or-a-colour-the-products-refuse
  ;; cases 303, 341, 343, 431, 432, 438
  (%edge-line-rows
   '(("(vla-put-layer lo \"NOPE\")" :error :error :error)
     ("(progn (vla-put-layer lo \"0\") (vla-put-color lo 256) nil)" nil nil nil)
     ("(vla-put-color lo 999)" :error :error :error)
     ("(setvar \"CLAYER\" \"NOPE\")" :error :error :error)
     ("(setvar \"CECOLOR\" \"999\")" :error :error :error)
     ("(vla-add (vla-get-layers (vla-get-activedocument (vlax-get-acad-object))) \"\")"
      :error :error :error)
     ("(entmod (subst '(8 . \"\") (assoc 8 (entget l)) (entget l)))" nil nil nil)))
  (loop for (dialect errno) in '((:autocad-2022 25) (:bricscad-v25 -1))
        do (is (eql errno (%cador-edge-run dialect
                                     (concatenate 'string +edge-line+
                                                  "(entmod (list (cons -1 l) '(8 . \"\")))
                                                   (getvar \"ERRNO\")")))
               "~S" dialect)))

(test ssget-of-a-string-that-is-no-mode
  ;; case 312; a mode cador lacks stays an error that says so
  (%edge-line-rows '(("(ssget \"BOGUS\")" :error :error nil)))
  (dolist (dialect +list-edge-dialects+)
    (let ((message (second (%cador-edge-run dialect "(ssget \"_WP\" '((0 0) (1 0) (1 1)))"))))
      (is (and message (search "does not yet support" message)) "~S: ~S" dialect message))))

(test geometry-arguments-of-the-catalogue
  ;; cases 72, 273, 276, 279, 280, 447, 448, 496, 497, 499, 230, 4, 12, 13
  (%edge-rows
   '(("(inters '(0 0) '(1 0) '(2 1) '(2 2) nil)" (2d0 0d0) (2d0 0d0) (2d0 0d0))
     ("(inters '(0 0) '(1 0) '(2 1) '(2 2) T)" nil nil nil)
     ("(inters '(0 0) '(1 0) '(2 1) '(2 2))" nil nil nil)
     ("(trans '(1 2 3) 0 99)" (1d0 2d0 3d0) (1d0 2d0 3d0) nil)
     ("(osnap '(3 4) \"_bogus\")" nil nil (3d0 4d0 0d0))
     ("(osnap '(3 4) \"_end,_mid\")" nil nil nil)
     ("(osnap nil \"_end\")" :error :error :error)
     ("(grdraw nil nil 1)" :error :error :error)
     ("(grdraw '(0 0) '(1 1) 1)" nil nil nil)
     ("(cvunit nil \"inch\" \"cm\")" :error :error :error)
     ("(read-line nil)" :error :error :error)
     ("(read-char nil)" :error :error :error)
     ("(menucmd nil)" :error :error :error)
     ("(menucmd \"Gbogus.ID_Nope=~\")" nil nil nil)
     ("(setq)" :error :error :error)
     ("(/ 0.0 0.0)" :error :error :error)
     ("(expt 0.0 1)" 0d0 0d0 0d0)
     ("(expt 0 -1)" #.(clautolisp.autolisp-reader:autolisp-infinity nil) :error
      #.(clautolisp.autolisp-reader:autolisp-infinity nil)))))

;;; probes/sunset/probe-catalogue-gaps-7.lsp, -8.lsp and -9.lsp (2026-12-23),
;;; AutoCAD 2022, BricsCAD V25 / V27; results in probes/sunset/results/.

(defparameter +edge-entmod+
  "(progn
     (setq l (entmakex '((0 . \"LINE\") (62 . 3) (10 0.0 0.0 0.0) (11 10.0 0.0 0.0)))
           p (entmakex '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\")
                         (90 . 3) (70 . 0) (10 0.0 0.0) (42 . 0.5) (10 10.0 0.0) (10 10.0 10.0))))
     (defun g (e c) (mapcar 'cdr (vl-remove-if-not '(lambda (x) (= (car x) c)) (entget e))))
     (defun em (e l) (if (entmod (cons (cons -1 e) l)) 1 0)))
   ")

(defun %edge-entmod-rows (rows)
  (let ((*edge-runner* '%cador-edge-run))
    (%edge-rows (loop for (source . expected) in rows
                      collect (cons (concatenate 'string +edge-entmod+ source) expected)))))

(test entmod-keeps-the-groups-its-list-lacks
  (%edge-entmod-rows
   '(("(list (em l '((62 . 5))) (g l 62) (g l 10) (g l 11))"
      (1 (5) ((0d0 0d0 0d0)) ((10d0 0d0 0d0))) (1 (5) ((0d0 0d0 0d0)) ((10d0 0d0 0d0)))
      (1 (5) ((0d0 0d0 0d0)) ((10d0 0d0 0d0))))
     ;; even one that a list from ENTGET lost
     ("(progn (entmod (vl-remove-if '(lambda (x) (= (car x) 62)) (entget l))) (g l 62))"
      (3) (3) (3))
     ("(progn (em l '((62 . 5) (62 . 6))) (g l 62))" (6) (6) (6))
     ("(progn (em l '((62 . 256))) (g l 62))" nil nil nil)
     ;; the entity's own groups: BricsCAD takes them after the marker only
     ("(progn (em l '((10 1.0 1.0 1.0))) (g l 10))"
      ((1d0 1d0 1d0)) ((1d0 1d0 1d0)) ((0d0 0d0 0d0)))
     ("(progn (em l '((100 . \"AcDbLine\") (10 1.0 1.0 1.0))) (g l 10))"
      ((1d0 1d0 1d0)) ((1d0 1d0 1d0)) ((1d0 1d0 1d0)))
     ;; the layer is made
     ("(progn (em l '((8 . \"NEW\"))) (if (tblsearch \"LAYER\" \"NEW\") 1 0))" 1 1 1))))

(test entmod-refuses-and-changes-nothing
  (%edge-entmod-rows
   '(("(list (em l '((0 . \"CIRCLE\") (40 . 2.0))) (if (= (g l 0) '(\"LINE\")) 1 0) (g l 62))"
      (0 0 (3)) (0 0 (3)) (0 0 (3)))
     ("(list (em l '((62 . 5) (6 . \"NOLT\"))) (g l 62))" (0 (3)) (0 (3)) (0 (3)))
     ("(list (em l '((8 . \"a*b\"))) (g l 62))" (0 (3)) (0 (3)) (0 (3)))
     ("(list (em l '((62 . 5) (40 . 2.0))) (g l 62))" (1 (5)) (0 (3)) (1 (5)))))
  (loop for (list errno) in '(("(0 . \"CIRCLE\")" 24) ("(6 . \"NOLT\")" 26) ("(40 . 2.0)" 30)
                              ("(8 . \"a*b\")" 25))
        do (is (eql errno (%cador-edge-run
                           :autocad-2022
                           (format nil "~A(em l '(~A)) (getvar \"ERRNO\")" +edge-entmod+ list)))
               "~A" list)))

(test entmod-of-an-lwpolyline-with-some-groups
  (%edge-entmod-rows
   '(("(list (em p '((62 . 4))) (g p 62) (g p 90) (length (g p 10)))"
      (1 (4) (3) 3) (1 nil (3) 3) (1 (4) (3) 3))
     ("(list (em p '((100 . \"AcDbPolyline\") (90 . 9) (10 1.0 1.0) (10 2.0 2.0))) (g p 90) (g p 10))"
      (1 (2) ((1d0 1d0) (2d0 2d0)))
      (0 (3) ((0d0 0d0) (10d0 0d0) (10d0 10d0)))
      (1 (2) ((1d0 1d0) (2d0 2d0))))
     ;; the whole list back, changed
     ("(progn (entmod (subst '(70 . 1) '(70 . 0) (entget p))) (list (g p 70) (length (g p 10))))"
      ((1) 3) ((1) 3) ((1) 3)))))

(defparameter +edge-circles+
  "(progn
     (defun ly (n f c) (entmakex (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\")
       '(100 . \"AcDbLayerTableRecord\") (cons 2 n) (cons 70 f) (cons 62 c) '(6 . \"Continuous\"))))
     (defun ci (r lay) (entmakex (list '(0 . \"CIRCLE\") (cons 8 lay) '(10 0.0 0.0 0.0) (cons 40 r))))
     (defun hs (s / i r) (if s (progn (setq i 0) (repeat (sslength s)
       (setq r (cons (fix (cdr (assoc 40 (entget (ssname s i))))) r) i (1+ i))) (reverse r))))
     (ly \"FROZ\" 1 7) (ly \"LOCK\" 4 7) (ly \"OFF\" 0 -7)
     (ci 1.0 \"0\") (ci 2.0 \"FROZ\") (ci 3.0 \"LOCK\") (ci 4.0 \"OFF\"))
   ")

(test ssget-order-and-the-modes-a-l-p
  (let ((*edge-runner* '%cador-edge-run))
    (%edge-rows
     (loop for (source . expected) in
           '(("(hs (ssget \"_X\"))" (4 3 2 1) (4 3 2 1) (4 3 2 1))
             ("(hs (ssget \"_A\"))" (4 3 1) (4 3 1) (4 3 1))
             ("(hs (ssget \"_L\"))" (4) (3) (4))
             ("(hs (ssget \"_L\" '((40 . 1.0))))" nil nil nil)
             ("(hs (ssget \"_P\"))" nil nil nil)
             ("(progn (ssget \"_X\" '((40 . 1.0))) (ssget \"_X\" '((40 . 9.0))) (hs (ssget \"_P\")))"
              (1) (1) (1))
             ("(progn (setq s (ssget \"_X\")) (entdel (ssname s 0)) (hs (ssget \"_P\")))"
              (3 2 1) (3 2 1) (3 2 1))
             ("(hs (ssget \"XX\"))" :error (4 3 2 1) nil))
           collect (cons (concatenate 'string +edge-circles+ source) expected)))))

(test an-erased-entity-is-no-object
  (%edge-line-rows
   '(("(progn (entdel l) (vlax-ename->vla-object l))" nil nil nil)
     ("(progn (entdel l) (if (vlax-erased-p l) 1 0))" 1 1 1)
     ("(vlax-erased-p l)" nil nil nil)
     ("(progn (entdel l) (vlax-curve-getStartPoint l))" :error :error :error)
     ("(progn (entdel l) (trans '(1 2 3) 0 l))" (1d0 2d0 3d0) nil (1d0 2d0 3d0)))))

(test current-properties-the-drawing-lacks
  (%edge-line-rows
   '(("(setvar \"CELTYPE\" \"NOPE\")" :error :error :error)
     ("(setvar \"TEXTSTYLE\" \"NOPE\")" :error :error :error)
     ("(setvar \"CECOLOR\" \"x\")" :error :error :error)
     ("(setvar \"CECOLOR\" \"RGB:1,2,300\")" :error :error :error)
     ("(progn (setvar \"CECOLOR\" \"256\") (if (= (getvar \"CECOLOR\") \"BYLAYER\") 1 0))" 1 1 1)
     ("(progn (setvar \"CECOLOR\" \"RGB:1,2,3\") (setvar \"CELTYPE\" \"ByBlock\") 1)" 1 1 1)
     ("(vla-put-linetype lo \"NOPE\")" :error :error :error)
     ("(progn (command \"_.-LAYER\" \"_S\" \"NOPE\" \"\") (tblsearch \"LAYER\" \"NOPE\"))"
      nil nil nil))))

(test geometry-rules-of-the-seventh-probe
  (with-strict-warnings
  (%edge-rows
   '(("(inters '(0 0 5) '(4 0 5) '(2 -1 5) '(2 2 5))" (2d0 0d0 5d0) (2d0 0d0 5d0) (2d0 0d0 5d0))
     ("(inters '(0 0 0) '(4 0 4) '(2 -1 2) '(2 2 2))" (2d0 0d0 2d0) (2d0 0d0 2d0) (2d0 0d0 2d0))
     ("(inters '(0 0 0) '(4 0 0) '(2 -1 1) '(2 2 1) nil)" nil nil nil)
     ("(inters '(0 0 5) '(4 0 5) '(2 -1 5) '(2 2))" (2d0 0d0) (2d0 0d0) (2d0 0d0))
     ("(trans '(1 2 3) 99 0)" nil nil nil)
     ("(trans '(1 2 3) 0 1.0)" (1d0 2d0 3d0) :error (1d0 2d0 3d0))
     ("(trans '(1 2 3) 0 '(0 0 0))" (1d0 2d0 3d0) (0d0 0d0 0d0) (1d0 2d0 3d0))
     ("(expt 2 -1)" 0.5d0 0 1)
     ("(expt -1 -1)" -1d0 -1 -1)
     ("(expt 10 -3)" 0.001d0 0 0)
     ("(expt 0 0)" 1 :error 1)
     ("(cvunit \"a\" \"inch\" \"cm\")" :error :error :error)
     ("(cvunit '(1) \"inch\" \"cm\")" :error :error :error)
     ("(grvecs nil)" :error :error :error)
     ("(grvecs '(1 (0 0)))" nil :error nil)
     ("(grtext 1 2)" :error :error :error)
     ("(strlen (vl-list->string '(97 . 98)))" :error :error 1)))
  (loop for (dialect . expected) in '((:strict "xxbb" "abc" "xbc")
                                      (:autocad-2022 "xxbb" "abc" "ybc")
                                      (:bricscad-v25 "xxbb" "abc" "xbc"))
        do (is (equal expected
                      (list (%edge-string dialect "(vl-string-translate \"ab\" \"x\" \"aabb\")")
                            (%edge-string dialect "(vl-string-translate \"abc\" \"\" \"abc\")")
                            (%edge-string dialect "(vl-string-translate \"aa\" \"xy\" \"abc\")")))
               "~S" dialect))))

(test command-s-of-a-name-that-is-no-command
  ;; deferred-error-catalogue-command, case 389: an error on AutoCAD 2022, nil on
  ;; BricsCAD; COMMAND and VL-CMDF never signal
  (%edge-line-rows
   '(("(command-s \"_NOSUCHCMD\")" nil :error nil)
     ("(command-s \"NOSUCHCMD\" '(0 0))" nil :error nil)
     ("(apply 'command-s '(\"_NOSUCHCMD\"))" nil :error nil)
     ("(command \"_NOSUCHCMD\")" nil nil nil)
     ("(apply 'command '(\"_NOSUCHCMD\"))" nil nil nil)
     ;; an alias is no command name there
     ("(command-s \"_REC\" '(0 0) '(1 1))" nil :error nil)
     ;; commands AutoCAD has and cador has not: documented, or known to GETCNAME
     ("(command-s \"_.RENDER\")" nil nil nil)
     ("(command-s \"_-PURGE\" \"_A\" \"*\" \"_N\")" nil nil nil)
     ("(command-s \"_LINE\" '(0 0) '(5 5) \"\")" nil nil nil)
     ("(command-s)" nil nil nil)
     ("(command-s \"\")" nil nil nil))))
