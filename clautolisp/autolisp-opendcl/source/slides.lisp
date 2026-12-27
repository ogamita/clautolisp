(in-package #:clautolisp.autolisp-opendcl)

;;;; slides.lisp -- the functions of slide views.
;;;;
;;;; The renderer reads the slides, and keeps what is drawn on them until the
;;;; slide or the size of the control changes. Unlike with a picture box, one can
;;;; draw before the form is on the screen.

(defun take-slide ()
  "A file, then the name of the slide when it is a library: what the renderer
needs to read it."
  (let ((name (take-string)))
    (list (or (support-file name) name)
          (if (string-next-p) (take-string) ""))))

(define-asking-function :slide-view "Load" (take-slide))

(define-asking-function :slide-view "Clear" '())

(defun set-highlight (control)
  "What SetHighlight does, for a control of any class."
  (let ((colour (take-colour)))
    (no-more-arguments)
    (true-value (draw control `((:highlight ,colour))))))

(defun remove-highlight (control)
  (no-more-arguments)
  (true-value (draw control '((:highlight)))))

(define-list-function (control :slide-view) "SetHighlight"
  (set-highlight control))

(define-list-function (control :slide-view) "RemoveHighlight"
  (remove-highlight control))

;; two points; a corner, width, height; the same
(define-list-function (control :slide-view) "VectorImage"
  (true-value (draw control
                    (take-drawings :line '(:integer :integer :integer :integer
                                           :colour)))))

(define-list-function (control :slide-view) "FillImage"
  (true-value (draw control
                    (take-drawings :solid-rect '(:integer :integer :integer
                                                 :integer :colour)))))

(define-list-function (control :slide-view) "SlideImage"
  (true-value (draw control
                    (loop for (name x y width height (file slide))
                            in (take-drawings :slide '(:integer :integer :integer
                                                       :integer :slide))
                          collect (list name x y width height file slide)))))

;; The drawings are on the screen already.
(define-list-function (control :slide-view) "EndImage"
  (no-more-arguments)
  (autolisp-true-symbol))
