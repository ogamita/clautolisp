(in-package #:clautolisp.autolisp-opendcl)

;;;; forms.lisp -- the functions of any form and of any control: where they are,
;;;; whether they can be seen, the focus, the timer.
;;;;
;;;; The renderer does all of this, for forms that are active. As in
;;;; list-controls.lisp, this does what OpenDCL does where its documentation says
;;;; something else. The renderer says what size a form gets.

(defun ask-form (form function &rest arguments)
  (ask-renderer (form-itself form) function arguments))

(defun take-active-control ()
  "A form or a control; its form is active."
  (let ((control (take-control)))
    (unless (form-number (control-form control))
      (argument-error "the form of ~A is not active" (control-path control)))
    control))

;;; Forms

(macrolet ((define-questions (&rest names)
             `(progn
                ,@(loop for name in names
                        collect `(define-opendcl-function ,name
                                   (let ((form (take-active-form)))
                                     (no-more-arguments)
                                     (ask-form form ,name)))))))
  (define-questions "Form-IsEnabled" "Form-IsVisible" "Form-RecalcLayout"))

(define-opendcl-function "Form-Center"
  (let* ((form (take-active-form))
         (width (take-optional-integer nil))
         (height (and width (take-integer))))
    (no-more-arguments)
    (if (and width (< 0 width) (< 0 height))
        (ask-form form "Form-Center" width height)
        (ask-form form "Form-Center"))))

(define-opendcl-function "Form-Resize"
  (let* ((form (take-active-form))
         (width (take-integer))
         (height (take-integer)))
    (no-more-arguments)
    (ask-form form "Form-Resize" width height)))

(define-opendcl-function "Form-Enable"
  ;; whether it was disabled
  (let ((form (take-active-form))
        (enable (take-optional-flag t)))
    (no-more-arguments)
    (ask-form form "Form-Enable" enable)))

(define-opendcl-function "Form-Hide"
  (let ((form (take-active-form))
        (hide (take-optional-flag t)))
    (no-more-arguments)
    (ask-form form "Form-Hide" hide)))

(define-opendcl-function "Form-StartTimer"
  (let* ((form (take-active-form))
         (time (cond ((and *arguments* (null (first *arguments*)))
                      (pop *arguments*)
                      -1)
                     (t (take-optional-integer -1)))))
    (no-more-arguments)
    (ask-form form "Form-StartTimer" time)))

(define-opendcl-function "Form-GetControlArea"
  (let ((form (form-itself (take-form))))
    (no-more-arguments)
    (list (control-value form "Width") (control-value form "Height"))))

(define-opendcl-function "Form-SetMinMaxSizes"
  (let* ((form (form-itself (take-form)))
         (sizes (loop repeat 4 collect (take-integer)))
         (done t))
    (no-more-arguments)
    (loop for name in '("MinWidth" "MinHeight" "MaxWidth" "MaxHeight")
          for size in sizes
          do (if (assoc name (control-properties form) :test #'string-equal)
                 (set-property form name size)
                 (setf done nil)))
    (true-value done)))

(define-opendcl-function "Form-IsFloating"
  ;; nothing here is docked
  (take-active-form)
  (no-more-arguments)
  (autolisp-true-symbol))

;; These are for the tabs of the options of a CAD, which are not there.
(define-opendcl-function "Form-IsApplyEnabled"
  (take-active-form)
  (no-more-arguments)
  nil)

(define-opendcl-function "Form-SetApplyEnabled"
  (take-active-form)
  (take-optional-flag t)
  (no-more-arguments)
  nil)

(define-opendcl-function "Form-CloseAll"
  (let ((types (take-optional-integer 0)))
    (no-more-arguments)
    (dolist (form (copy-list *active-forms*))
      ;; the handlers of one can close another
      (when (and (form-number form)
                 (null (form-parent form))
                 (or (zerop types)
                     (logbitp (position (form-type form) *form-types*) types)))
        (with-renderer-errors (close-form form -1))))
    nil))

;;; Controls, and forms too

(macrolet ((define-questions (&rest names)
             `(progn
                ,@(loop for name in names
                        collect `(define-opendcl-function ,name
                                   (let ((control (take-active-control)))
                                     (no-more-arguments)
                                     (ask-renderer control ,name '())))))))
  (define-questions "Control-GetPos" "Control-GetHWND" "Control-Redraw"
    "Control-SetFocus"))

(define-opendcl-function "Control-SetPos"
  (let* ((control (take-active-control))
         (place (list* (take-integer) (take-integer)
                       (loop repeat 2 collect (take-optional-integer -1)))))
    (no-more-arguments)
    (ask-renderer control "Control-SetPos" place)))

(define-opendcl-function "Control-ZOrder"
  (let ((control (take-active-control))
        (direction (take-integer)))
    (no-more-arguments)
    (unless (<= 0 direction 1)
      (argument-error "0, the bottom, or 1, the top, is expected"))
    (ask-renderer control "Control-ZOrder" (list direction))))

(define-opendcl-function "Control-ShowToolTip"
  (let* ((control (take-active-control))
         (place (loop repeat 2 collect (take-optional-integer -1))))
    (no-more-arguments)
    (ask-renderer control "Control-ShowToolTip" place)))

(defun describe-control (control deep)
  (format *standard-output* "~&~A: ~A, number ~D~%" (control-path control)
          (control-class-name control) (control-id control))
  (when deep
    (loop for (name . value) in (append (control-properties control)
                                        (control-events control))
          do (format *standard-output* "  ~A = ~S~%" name value))))

(define-opendcl-function "Control-Dump"
  (let ((control (take-control))
        (deep (take-optional-flag nil)))
    (no-more-arguments)
    (describe-control control deep)
    (autolisp-true-symbol)))

(define-opendcl-function "Form-Dump"
  (let ((form (take-form))
        (deep (take-optional-flag nil)))
    (no-more-arguments)
    (describe-control (form-itself form) nil)
    (when deep
      (dolist (control (rest (form-controls form)))
        (describe-control control nil)))
    (autolisp-true-symbol)))
