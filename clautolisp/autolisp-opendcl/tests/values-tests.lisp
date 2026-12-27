;;;; values-tests.lisp -- sliders, progress bars and the other controls that show
;;;; a number, and hyperlinks.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun values-project ()
  "Main has one of each."
  (flet ((control-with (type id name left top width height events &rest properties)
           (control type id
                    (append (list (name-property name))
                            (loop for name in events
                                  collect (event name (format nil "c:~A" name)))
                            properties
                            (placed left top width height)))))
    (project
     (list
      (form 0 "main" "" -1
            (list
             (control 1 1 (list (name-property "Main")
                                (integer-property "Width" 400)
                                (integer-property "Height" 300)
                                (event "Initialize" "c:Main#OnInitialize")))
             (control-with 12 2 "Slide" 0 0 200 40 '("Scroll" "ReleasedCapture")
                           (flag-property "IsTabStop" t)
                           (integer-property "MinValue" 0)
                           (integer-property "MaxValue" 100)
                           (integer-property "SmallChange" 2)
                           (integer-property "LargeChange" 10)
                           (integer-property "Value" 20))
             (control-with 11 3 "Bar" 200 0 200 18 '("Scroll" "Scrolled")
                           (integer-property "MinValue" 0)
                           (integer-property "MaxValue" 100)
                           (integer-property "SmallChange" 3)
                           (integer-property "Value" 50))
             (control-with 19 4 "Spin" 0 50 20 40 '("Changed")
                           (integer-property "Orientation" 1)
                           (integer-property "MinValue" 1)
                           (integer-property "MaxValue" 3)
                           (integer-property "Value" 3))
             (control-with 21 5 "Angle" 50 50 100 100 '("Scroll")
                           (integer-property "Value" 90))
             (control-with 18 6 "Progress" 200 50 150 18 '()
                           (integer-property "MinValue" 5)
                           (integer-property "MaxValue" 100)
                           (integer-property "Value" 10))
             (control-with 20 7 "Link" 200 100 100 18 '()
                           (text-property "Caption" "nowhere")
                           (text-property "Hyperlink" "")))))
     '())))

(test a-progress-bar-begins-again
  (call-with-opendcl
   '((:reply 1 (:ok t)) (:reply 2 (:ok t))
     (:form-closed 1 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project)
                (defun c:Main#OnInitialize (/)
                  (setq trace
                    (list (dcl-ProgressBar-SetPos Demo/Main/Progress 60)
                          (dcl-Control-GetValue Demo/Main/Progress)
                          (dcl-ProgressBar-Reset Demo/Main/Progress)
                          (dcl-Control-GetValue Demo/Main/Progress))))
                (dcl-Form-Show Demo/Main)")
     (is (equal "(T 10 T 5)" (evaluate "(vl-prin1-to-string trace)")))
     (is (equal '((:request 1 :call 1 6 "ProgressBar-SetPos" (60))
                  (:property-set 1 6 "Value" 5)
                  (:request 2 :call 1 6 "ProgressBar-Reset" ()))
                (remove-if-not (lambda (message)
                                 (member (first message) '(:request :property-set)))
                               (renderer-messages)))))
   (values-project)))

(test what-the-user-moves-is-the-value
  (call-with-opendcl
   '((:property-changed 1 2 "Value" 22) (:event 1 2 "Scroll" (22))
     (:property-changed 1 4 "Value" 1) (:event 1 4 "Changed" (1 -2))
     (:form-closed 1 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project)
                (setq trace nil)
                (defun c:Scroll (value /)
                  (setq trace (cons (list value (dcl-Control-GetValue Demo/Main/Slide))
                                    trace)))
                (defun c:Changed (value delta /)
                  (setq trace (cons (list value delta) trace)))
                (dcl-Form-Show Demo/Main)")
     (is (equal "((1 -2) (22 22))" (evaluate "(vl-prin1-to-string trace)"))))
   (values-project)))

(test the-qt-renderer-shows-values
  (call-with-user
   '((:click "Main" "Slide" 190 20) (:key "Main" :down)
     (:click "Main" "Bar" 195 9)
     (:click "Main" "Spin" 10 35) (:click "Main" "Spin" 10 5)
     (:click "Main" "Spin" 10 5)
     (:click "Main" "Angle" 5 50)
     (:key "Main" :enter))
   (lambda ()
     (let ((said
             (with-output-to-string (*standard-output*)
               (evaluate
                "(dcl-Project-Load project)
                 (setq trace nil)
                 (defun note (x) (setq trace (append trace (list x))))
                 (defun c:Main#OnInitialize (/)
                   (note (dcl-ProgressBar-SetPos Demo/Main/Progress 60))
                   (note (dcl-ProgressBar-Reset Demo/Main/Progress)))
                 (defun c:Scroll (value /) (note value))
                 (defun c:Scrolled (value /) (note (list 'scrolled value)))
                 (defun c:ReleasedCapture (value /) (note (list 'released value)))
                 (defun c:Changed (value delta /) (note (list value delta)))
                 (dcl-Form-Show Demo/Main)"))))
       (is (string= "" said)))
     (is (equal "(T T 30 (RELEASED 30) 32 53 (SCROLLED 53) (2 -1) (3 1) (3 1) 180)"
                (evaluate "(vl-prin1-to-string trace)"))))
   (values-project)))
