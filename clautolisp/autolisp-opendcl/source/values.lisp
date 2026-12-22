(in-package #:clautolisp.autolisp-opendcl)

;;;; values.lisp -- the functions of the controls that show a number.
;;;;
;;;; Sliders, scroll bars, spin buttons and angle sliders have only the property
;;;; Value and their events, which runtime.lisp deals with. Progress bars have two
;;;; functions.

(define-list-function (control :progress-bar) "Reset"
  ;; the time that the legend estimates begins now
  (no-more-arguments)
  (put-value control "Value" (control-value control "MinValue"))
  (ask-renderer control "ProgressBar-Reset" '()))

;; As in OpenDCL, which does not document it, the property Value stays as it was.
(define-asking-function :progress-bar "SetPos" (list (take-integer)))
