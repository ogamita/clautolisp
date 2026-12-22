(in-package #:clautolisp.autolisp-opendcl)

;;;; text-boxes.lisp -- text boxes, whose lines, selection and corrections only the
;;;; renderer knows: these functions all ask it.
;;;;
;;;; A position is that of a character in the Text property, where the end of a line
;;;; is two of them.

(macrolet ((define-simple (&rest names)
             `(progn ,@(loop for name in names
                             collect `(define-asking-function :text-box ,name '())))))
  ;; GetSel gives the end before the start, as OpenDCL does whatever its manual says.
  (define-simple "GetFilter" "GetFirstVisibleLine" "GetLineCount" "GetSel"
                 "IsModified" "Undo"))

(define-asking-function :text-box "GetLine" (list (take-integer)))
(define-asking-function :text-box "GetLineLength" (list (take-integer)))
(define-asking-function :text-box "LineScroll" (list (take-integer)))
(define-asking-function :text-box "SetTabStops" (list (take-integer)))
(define-asking-function :text-box "ReplaceSel" (list (take-string)))
(define-asking-function :text-box "SetFilter" (list (take-string)))
(define-asking-function :text-box "SetSel"
  (let* ((start (take-integer))
         (end (take-integer)))
    (list start end (take-optional-flag nil))))
