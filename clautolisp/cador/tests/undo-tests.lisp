(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;; --- The undo subsystem (cador-undo-subsystem.issue) ---------------
;;;
;;; Groups (Document.StartUndoMark / EndUndoMark, UNDO _Begin / _End) with
;;; UNDOCTL bit 8, marks (UNDO _Mark, UNDOMARKS), and the rollbacks U,
;;; UNDO n and UNDO _Back restoring the drawing database.

(defun %ut-command (mock &rest tokens)
  (clautolisp.autolisp-host:host-command mock tokens))

(defun %ut-document (mock)
  (host-vlax-get-property mock (host-vlax-get-acad-object mock) "ActiveDocument"))

(defun %ut-types (mock)
  (let ((types '()) (e (host-entnext mock nil)))
    (loop while e
          do (push (autolisp-string-value (cdr (assoc 0 (host-entget mock e)))) types)
             (setq e (host-entnext mock e)))
    (nreverse types)))

(defun %ut-group-active-p (mock)
  (logtest 8 (host-getvar mock "UNDOCTL")))

(test undo-document-has-start-and-end-undo-mark
  (let* ((mock (make-cador))
         (doc (%ut-document mock)))
    (is (host-vlax-method-applicable-p mock doc "StartUndoMark"))
    (is (host-vlax-method-applicable-p mock doc "ENDUNDOMARK"))
    (is (= 53 (host-getvar mock "UNDOCTL")))
    (is (null (host-vlax-invoke-method mock doc "STARTUNDOMARK" '())))
    (is (= 61 (host-getvar mock "UNDOCTL")))
    (is (null (host-vlax-invoke-method mock doc "ENDUNDOMARK" '())))
    (is (= 53 (host-getvar mock "UNDOCTL")))))

(test undo-groups-do-not-nest
  ;; AutoCAD 2022, BricsCAD V25 and V27: probe-marked-questions-2.lsp and -3.lsp, 2026-12-25
  (let* ((mock (make-cador))
         (doc (%ut-document mock)))
    (host-vlax-invoke-method mock doc "StartUndoMark" '())
    (%ut-command mock "._undo" "_begin")
    (is (%ut-group-active-p mock))
    (%ut-command mock "._undo" "_end")
    (is (not (%ut-group-active-p mock)))
    ;; An unmatched end is harmless.
    (host-vlax-invoke-method mock doc "EndUndoMark" '())
    (is (not (%ut-group-active-p mock)))))

(test undo-marks-are-counted
  (let ((mock (make-cador)))
    (is (= 0 (host-getvar mock "UNDOMARKS")))
    (%ut-command mock "._undo" "_mark")
    (%ut-command mock "._undo" "_m")
    (is (= 2 (host-getvar mock "UNDOMARKS")))
    (%ut-command mock "._undo" "_back")
    (is (= 1 (host-getvar mock "UNDOMARKS")))))

(test undo-u-undoes-the-last-command
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._circle" "0,0" "5")
    (let ((circle (host-entlast mock)))
      (is (equal '("LINE" "CIRCLE") (%ut-types mock)))
      (%ut-command mock "._U")
      (is (equal '("LINE") (%ut-types mock)))
      ;; The undone entity reads as erased.
      (is (null (host-entget mock circle)))
      (%ut-command mock "._undo" "1")
      (is (null (%ut-types mock)))
      ;; Nothing left to undo: a no-op, not an error.
      (%ut-command mock "._u")
      (is (null (%ut-types mock))))))

(test undo-n-undoes-several-commands
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._circle" "0,0" "5")
    (%ut-command mock "._circle" "0,0" "6")
    (%ut-command mock "._undo" "2")
    (is (equal '("LINE") (%ut-types mock)))))

(test undo-with-no-count-takes-its-default-and-undoes-one
  ;; UNDO prompts "Enter the number ... <1>"; RETURN at the prompt, or the input
  ;; ending right after UNDO (what the cadgui command line sends: UNDO then
  ;; end-of-input, with no second RETURN), must take the advertised <1> default
  ;; and undo one step -- not end having undone nothing. This is the engine half
  ;; of pjb's "_UNDO does nothing" on thalassa
  ;; (deferred-cadgui-undo-typed-undo-default). U and the Cmd-Z / Edit>Undo menu
  ;; item (which sends _U) already worked; typed UNDO did not.
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._circle" "0,0" "5")
    (is (equal '("LINE" "CIRCLE") (%ut-types mock)))
    (%ut-command mock "._undo")                 ; no count: default <1>
    (is (equal '("LINE") (%ut-types mock)))
    ;; RETURN (empty token) at the prompt behaves the same.
    (%ut-command mock "._undo" "")
    (is (null (%ut-types mock)))))

(test undo-u-restores-a-modified-entity-in-place
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (let* ((line (host-entlast mock))
           (ss (host-ssget mock nil :mode "X")))
      (%ut-command mock "._move" ss "" "0,0" "10.0,5.0")
      (is (= 10d0 (first (cdr (assoc 10 (host-entget mock line))))))
      (%ut-command mock "._u")
      ;; Same ename, original geometry.
      (is (= 0d0 (first (cdr (assoc 10 (host-entget mock line))))))
      (is (eq line (host-entlast mock))))))

(test undo-u-undoes-a-whole-group
  (let* ((mock (make-cador))
         (doc (%ut-document mock)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (host-vlax-invoke-method mock doc "StartUndoMark" '())
    (%ut-command mock "._circle" "0,0" "5")
    (host-entmake mock (list (cons 0 (make-autolisp-string "LINE"))
                             (list 10 0d0 0d0 0d0) (list 11 2d0 2d0 0d0)))
    (%ut-command mock "._circle" "0,0" "6")
    (host-vlax-invoke-method mock doc "EndUndoMark" '())
    (is (equal '("LINE" "CIRCLE" "LINE" "CIRCLE") (%ut-types mock)))
    (%ut-command mock "._U")
    (is (equal '("LINE") (%ut-types mock)))))

(test a-second-begin-ends-the-open-undo-group
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._undo" "_begin")
    (%ut-command mock "._circle" "0,0" "5")
    (%ut-command mock "._undo" "_begin")
    (%ut-command mock "._circle" "0,0" "6")
    (%ut-command mock "._line" "0,0" "1,5" "")
    (%ut-command mock "._undo" "_end")
    (%ut-command mock "._U")
    (is (equal '("LINE" "CIRCLE") (%ut-types mock)))
    (%ut-command mock "._U")
    (is (equal '("LINE") (%ut-types mock)))))

(test undo-back-rolls-back-to-the-mark-inside-a-group
  ;; The SCHMS+ checkpoint idiom: inside a group, mark, work, back.
  (let* ((mock (make-cador))
         (doc (%ut-document mock)))
    (host-vlax-invoke-method mock doc "StartUndoMark" '())
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._undo" "_mark")
    (%ut-command mock "._circle" "0,0" "5")
    (%ut-command mock "._layer" "_m" "MURS" "")
    (is (string= "MURS" (sysvar-cell-value (cador-sysvar mock "CLAYER"))))
    (%ut-command mock "._undo" "_back")
    (is (equal '("LINE") (%ut-types mock)))
    (is (null (cador-find-table-record mock :layer "MURS")))
    (is (string= "0" (sysvar-cell-value (cador-sysvar mock "CLAYER"))))
    (is (= 0 (host-getvar mock "UNDOMARKS")))
    ;; Still inside the group.
    (is (%ut-group-active-p mock))
    (host-vlax-invoke-method mock doc "EndUndoMark" '())
    (is (not (%ut-group-active-p mock)))))

(test undo-back-without-mark-undoes-everything
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._circle" "0,0" "5")
    (%ut-command mock "._undo" "_back" "_yes")
    (is (null (%ut-types mock)))))

(test undo-back-without-mark-answered-no-keeps-everything
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._undo" "_back" "_no")
    (is (equal '("LINE") (%ut-types mock)))))

(test undo-handle-not-reused-after-undo
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (let ((first-handle (cdr (assoc 5 (host-entget mock (host-entlast mock))))))
      (%ut-command mock "._u")
      (%ut-command mock "._line" "0,0" "1,0" "")
      (is (not (equal (autolisp-string-value first-handle)
                      (autolisp-string-value
                       (cdr (assoc 5 (host-entget mock (host-entlast mock)))))))))))

(test undo-control-none-disables-undo
  (let ((mock (make-cador)))
    (%ut-command mock "._undo" "_control" "_none")
    (is (= 0 (logand 1 (host-getvar mock "UNDOCTL"))))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (%ut-command mock "._u")
    (is (equal '("LINE") (%ut-types mock)))
    (%ut-command mock "._undo" "_c" "_all")
    (is (= 1 (logand 1 (host-getvar mock "UNDOCTL"))))))

(test undo-commands-inside-a-lisp-command-are-one-step
  ;; Nested engine commands do not make steps of their own.
  (let ((mock (make-cador)))
    (%ut-command mock "._line" "0,0" "1,0" "")
    (let ((clautolisp.cador::*cador-command-nesting* 1))
      (%ut-command mock "._circle" "0,0" "5")
      (%ut-command mock "._circle" "0,0" "6"))
    ;; Both circles belong to the line's step.
    (%ut-command mock "._u")
    (is (null (%ut-types mock)))))
