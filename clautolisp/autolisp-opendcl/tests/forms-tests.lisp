;;;; forms-tests.lisp -- the functions of any form and of any control.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun moving-project ()
  "The modal form Main, with the text boxes A and B, and a modeless one, Other."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (integer-property "MinWidth" 0)
                              (integer-property "MinHeight" 0)
                              (integer-property "MaxWidth" 0)
                              (integer-property "MaxHeight" 0)
                              (flag-property "AllowResizing" t)
                              (text-property "TitleBarText" "Title")
                              (event "Initialize" "c:Main#OnInitialize")
                              (event "Size" "c:Size")
                              (event "Timer" "c:Timer")))
           (control 6 2 (list* (name-property "A")
                               (flag-property "Enabled" t)
                               (integer-property "FilterStyle" 0)
                               (integer-property "TextLimit" 20)
                               (flag-property "IsTabStop" t)
                               (event "SetFocus" "c:FocusA")
                               (placed 10 10 100 20)))
           (control 6 3 (list* (name-property "B")
                               (integer-property "FilterStyle" 0)
                               (flag-property "IsTabStop" t)
                               (event "SetFocus" "c:FocusB")
                               (placed 10 40 100 20)))))
    (form 1 "other" "" -1
          (list (control 1 1 (list (name-property "Other")
                                   (integer-property "Width" 100)
                                   (integer-property "Height" 100))))))
   '()))

(defun value-with-forms (program &optional messages)
  (value-in-form (concatenate 'string "(setq f Demo/Main a Demo/Main/A)" program)
                 messages (moving-project)))

(test a-form-has-a-size-and-limits
  (multiple-value-bind (value sent)
      (value-with-forms
       "(list (dcl-Form-GetControlArea f)
              (dcl-Form-Resize f 400 250) (dcl-Form-GetControlArea f)
              (dcl-Control-GetWidth f)
              (dcl-Form-Resize f 0 250) (dcl-Form-GetControlArea f)
              (dcl-Form-Center f 320 220) (dcl-Form-GetControlArea f)
              (dcl-Form-Center f -1 5) (dcl-Form-GetControlArea f)
              (dcl-Form-SetMinMaxSizes f 10 20 500 600)
              (dcl-Control-GetMaxHeight f)
              (dcl-Form-SetMinMaxSizes Demo/Other 1 2 3 4)
              (dcl-Form-GetControlArea Demo/Other))"
       '((:property-changed 1 0 "Width" 400) (:property-changed 1 0 "Height" 250)
         (:reply 1 (:ok t)) (:reply 2 (:ok nil))
         (:property-changed 1 0 "Width" 320) (:property-changed 1 0 "Height" 220)
         (:reply 3 (:ok t))
         (:reply 4 (:ok t))))
    (is (equal '((300 200) t (400 250) 400 nil (400 250) t (320 220) t (320 220)
                 t 600 nil (100 100))
               value))
    (is (equal '((:request 1 :call 1 0 "Form-Resize" (400 250))
                 (:request 2 :call 1 0 "Form-Resize" (0 250))
                 (:request 3 :call 1 0 "Form-Center" (320 220))
                 (:request 4 :call 1 0 "Form-Center" ())
                 (:property-set 1 0 "MinWidth" 10)
                 (:property-set 1 0 "MinHeight" 20)
                 (:property-set 1 0 "MaxWidth" 500)
                 (:property-set 1 0 "MaxHeight" 600))
               (remove-if-not (lambda (message)
                                (member (first message)
                                        '(:request :property-set)))
                              sent)))))

(test these-functions-have-other-names
  (is (equal '("Title" t "New" 20 t 30 (1 2 3 4) t t t nil nil)
             (value-with-forms
              "(list (dcl-Form-GetTitleBarText f) (dcl-Form-SetTitleBarText f \"New\")
                     (dcl-Control-GetTitleBarText f)
                     (dcl-Control-GetLimitText a) (dcl-Control-SetLimitText a 30)
                     (dcl-Control-GetTextLimit a)
                     (dcl-Form-GetRectangle f) (dcl-Control-TabOrder a 1)
                     (dcl-Control-ForceUpdateNow a) (dcl-Form-IsFloating f)
                     (dcl-Form-IsApplyEnabled f) (dcl-Form-SetApplyEnabled f T))"
              '((:reply 1 (:ok (1 2 3 4))) (:reply 2 (:ok t)) (:reply 3 (:ok t)))))))

(test these-functions-want-an-active-form
  (loop for (program message)
          in '(("Form-Center Demo/Other" "not active")
               ("Form-IsVisible Demo/Other" "not active")
               ("Control-GetPos Demo/Other" "not active")
               ("Form-Hide a" "a form is expected")
               ("Form-Center f 10" "too few")
               ("Form-Resize f 10" "too few")
               ("Control-SetPos a 10" "too few")
               ("Control-ZOrder a 2" "the top")
               ("Control-Redraw a 2" "too many"))
        for said = (value-with-forms
                    (format nil "(vl-catch-all-error-message
                                   (vl-catch-all-apply '(lambda () (dcl-~A))))"
                            program))
        do (is (search message said) "~A: ~S" program said)))

(test all-the-forms-can-be-closed
  (call-with-opendcl
   '((:reply 1 (:ok (0 0))) (:reply 2 (:ok (0 0))))
   (lambda ()
     (evaluate "(dcl-Project-Load project)
                (defun c:Main#OnInitialize (/)
                  (dcl-Form-Show Demo/Other)
                  (dcl-Form-CloseAll 1)
                  (setq left (list (dcl-Form-IsActive Demo/Main)
                                   (dcl-Form-IsActive Demo/Other)))
                  (dcl-Form-CloseAll 0)
                  (setq none (dcl-Form-IsActive Demo/Other)))
                (setq result (dcl-Form-Show Demo/Main))")
     (is (equal '(nil t) (evaluate "left")))
     (is (null (evaluate "none")))
     (is (eql -1 (evaluate "result"))))
   (moving-project)))

(test a-form-can-be-described
  (let ((said (with-output-to-string (*standard-output*)
                (value-with-forms "(dcl-Control-Dump a T) (dcl-Form-Dump f T)"))))
    (dolist (part '("Demo/Main/A: TextBox, number 2" "TextLimit = 20"
                    "Demo/Main/B: TextBox, number 3"))
      (is (search part said) "~A" part))))

(test the-qt-renderer-moves-forms-and-controls
  (call-with-user
   '((:type "Main" "A" "x") (:key "Main" :enter))
   (lambda ()
     (let ((said
             (with-output-to-string (*standard-output*)
               (evaluate
                "(dcl-Project-Load project)
                 (setq trace nil f Demo/Main a Demo/Main/A b Demo/Main/B)
                 (defun note (x) (setq trace (append trace (list x))))
                 (defun c:FocusA (/) (note 'a))
                 (defun c:FocusB (/) (note 'b))
                 (defun c:Size (w h /) (note (list 'size w h)))
                 (defun c:Main#OnInitialize (/)
                   (setq f Demo/Main a Demo/Main/A b Demo/Main/B)
                   ;; so that the user waits for the handler of the timer
                   (dcl-Control-SetEnabled a nil)
                   (note (list (dcl-Form-IsVisible f) (dcl-Control-SetFocus b)
                               (dcl-Control-ZOrder b 1)
                               (dcl-Control-SetPos b 20 50 120)
                               (dcl-Control-GetPos b)
                               (dcl-Control-GetLeft b) (dcl-Control-GetWidth b)
                               (dcl-Form-StartTimer f) (dcl-Form-StartTimer f 5))))
                 (defun c:Timer (/)
                   (note (list 'timer (dcl-Form-StartTimer f)
                               (dcl-Form-IsVisible f)
                               (dcl-Form-Resize f 350 240)
                               (dcl-Control-GetWidth f)
                               (progn (dcl-Control-SetPos f 5 6 200 100)
                                      (cddr (dcl-Control-GetPos f)))
                               (dcl-Form-Enable f nil) (dcl-Form-IsEnabled f)
                               (dcl-Form-Enable f T) (dcl-Form-IsEnabled f)
                               (dcl-Form-Hide f) (dcl-Form-IsVisible f)
                               (dcl-Form-Hide f nil) (dcl-Form-IsVisible f)
                               (dcl-Control-Redraw f) (dcl-Control-Redraw a)
                               (dcl-Control-ShowToolTip a)
                               (dcl-Form-RecalcLayout f)
                               (progn (dcl-Control-SetPos f 30 40)
                                      (mapcar '(lambda (x y) x)
                                              (dcl-Control-GetPos f) '(1 1)))))
                   (dcl-Control-SetEnabled a T))
                 (dcl-Form-Show f)"))))
       (is (string= "" said)))
     (is (equal "(nil nil T T (20 50 120 20) 20 120 nil T)"
                (evaluate "(vl-prin1-to-string (car trace))")))
     (is (equal "(TIMER nil T T 350 (200 100) nil nil T T T nil T T T T T T (30 40))"
                (evaluate "(vl-prin1-to-string
                              (car (vl-remove-if-not
                                    '(lambda (x) (and (listp x) (= (car x) 'timer)))
                                    trace)))")))
     ;; B is the first one now; the timer can be faster than the focus
     (is (equal "B" (evaluate "(vl-princ-to-string
                                  (car (vl-remove-if 'listp (cdr trace))))")))
     (is (null (evaluate "(vl-remove-if-not
                             '(lambda (x) (and (listp x) (= (car x) 'size)))
                             trace)"))))
   (moving-project)))

(test a-program-picks-in-the-drawing-between-two-appearances-of-a-form
  ;; as the programs for OpenDCL do: no control picks by itself
  (let ((*drawing-p* t))
    (call-with-user
     '((:type "Main" "Name" "first") (:click "Main" "Go")
       (:next "Main") (:click "Main" "Go"))
     (lambda ()
       (setf (clautolisp.cador:cador-prompt-stream
              (clautolisp.autolisp-runtime:current-evaluation-host))
             (make-string-input-stream (format nil "3,4~%")))
       (evaluate "(defun c:Main/Go#OnClicked (/)
                    (dcl-Form-Close Demo/Main (if point 1 5)))
                  (setq point nil results nil)
                  (while (= 5 (progn (setq result (dcl-Form-Show Demo/Main)
                                           results (cons result results))
                                     result))
                    (setq point (getpoint \"Point: \")
                          active (dcl-Form-IsActive Demo/Main)))")
       (is (equal '(5 1) (evaluate "(reverse results)")))
       (is (equal '(3d0 4d0 0d0) (evaluate "point")))
       (is (null (evaluate "active")))))))
