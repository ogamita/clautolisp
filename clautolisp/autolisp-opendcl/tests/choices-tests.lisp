;;;; choices-tests.lisp -- calendars, option lists and tab strips.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun choices-project ()
  "Main has an option list, Opt, two calendars, Day for a day and Days for several,
and the tabs One and Two, Strip, with a button in each."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 600)
                              (integer-property "Height" 400)
                              (event "Initialize" "c:Main#OnInitialize")))
           (control 28 2 (list* (name-property "Opt")
                                (flag-property "IsTabStop" t)
                                (texts-property "ButtonCaptionList" "a" "b" "c")
                                (integer-property "CurrentSelection" 0)
                                (event "SelChanged" "c:SelChanged")
                                (event "DblClicked" "c:DblClicked")
                                (placed 0 0 100 100)))
           (control 15 3 (list* (name-property "Day")
                                (event "SelChanged" "c:DayChanged")
                                (event "Select" "c:DaySelect")
                                (placed 100 0 200 180)))
           (control 15 4 (list* (name-property "Days")
                                (integer-property "MaxSelectCount" 5)
                                (placed 300 0 200 180)))
           (control 14 5 (list* (name-property "Strip")
                                (texts-property "TabCaptionList" "One" "Two" "Three")
                                (event "Changed" "c:Changed")
                                (event "SelChanging" "c:SelChanging")
                                (placed 0 200 300 150)))))
    (form 4 "one" "main" 0
          (list (control 1 1 (list (name-property "One")))
                (control 3 2 (list* (name-property "First")
                                    (placed 5 5 50 25)))))
    (form 4 "two" "main" 1
          (list (control 1 1 (list (name-property "Two")))
                (control 3 2 (list* (name-property "Second")
                                    (placed 5 5 50 25))))))
   '()))

(defparameter *choices-handlers*
  "(setq trace nil)
   (defun note (x) (setq trace (append trace (list x))))
   (defun c:SelChanged (index text /) (note (list 'sel index text)))
   (defun c:DblClicked (/) (note 'twice))
   (defun c:DayChanged (/) (note (list 'day (dcl-Calendar-GetCurSel Demo/Main/Day))))
   (defun c:DaySelect (/) (note 'select))
   (defun c:Changed (index /) (note (list 'tab index)))
   (defun c:SelChanging (index /) (note (list 'leaving index)) nil)")

(defmacro choices-give (value program &optional messages)
  `(is (equal ',value
              (value-in-form (concatenate 'string *choices-handlers*
                                          "(setq o Demo/Main/Opt s Demo/Main/Strip)"
                                          ,program)
                             ',messages (choices-project)))))

(test an-option-list-has-buttons
  (choices-give (3 "b" "" "" 0)
                "(list (dcl-OptionList-GetCount o)
                       (dcl-OptionList-GetButtonCaption o 1)
                       (dcl-OptionList-GetButtonCaption o 3)
                       (dcl-OptionList-GetButtonCaption o -1)
                       (dcl-OptionList-GetCurSel o))")
  (choices-give (3 5 t t nil nil t nil nil ("z" "a" "c" "d" "e" "f" "g"))
                "(list (dcl-OptionList-AddButton o \"d\")
                       (dcl-OptionList-AddList o '(\"e\" \"f\"))
                       (dcl-OptionList-InsertButton o 0 \"z\")
                       (dcl-OptionList-InsertString o 7 \"g\")
                       (dcl-OptionList-InsertButton o 9 \"g\")
                       (dcl-OptionList-InsertButton o -1 \"g\")
                       (dcl-OptionList-DeleteButton o 2)
                       (dcl-OptionList-DeleteButton o 7)
                       (dcl-OptionList-DeleteButton o -1)
                       (dcl-Control-GetButtonCaptionList o))")
  ;; what is selected stays, as in OpenDCL, even when it is not there any more
  (choices-give (t 2 t 2 0 t nil)
                "(list (dcl-OptionList-SetCurSel o 2) (dcl-OptionList-GetCurSel o)
                       (dcl-OptionList-Clear o) (dcl-OptionList-GetCurSel o)
                       (dcl-OptionList-GetCount o)
                       (dcl-OptionList-SetCurSel o -1)
                       (dcl-OptionList-GetCurSel o))")
  (choices-give (t nil nil ("" "tip"))
                "(list (dcl-OptionList-SetButtonTooltip o 1 \"tip\")
                       (dcl-OptionList-SetButtonTooltip o 3 \"tip\")
                       (dcl-OptionList-SetTttTitle o -1 \"tip\")
                       (dcl-Control-GetButtonToolTipList o))"))

(test tabs-change-and-call-the-handler
  (choices-give (t nil t t t nil ("One" "2" "Three") "((TAB 1) (TAB 0))")
                "(list (dcl-TabStrip-SetCurSel s 1) (dcl-TabStrip-SetCurSel s 7)
                       (dcl-TabStrip-HideTab s 1) (dcl-TabStrip-HideTab s 2)
                       (dcl-TabStrip-SetTabCaption s 1 \"2\")
                       (dcl-Tab-SetTabText s 3 \"4\")
                       (dcl-Control-GetTabCaptionList s)
                       (vl-prin1-to-string trace))"
                ((:reply 1 (:ok t)) (:reply 2 (:ok nil)) (:reply 3 (:ok 0))
                 (:reply 4 (:ok nil)))))

(test a-date-is-three-numbers
  (loop for (date message)
          in '(("\"x\"" "a date") ("'(2024 2)" "a date") ("'(2023 2 29)" "a date")
               ("'(2024 13 1)" "a date") ("'(2024 . 2)" "a date")
               ("'(2024 2 \"x\")" "a date") ("" "too few")
               ("'(2024 2 29) 1" "too many"))
        do (is (search message
                       (value-in-form
                        (format nil "(vl-catch-all-error-message
                                       (vl-catch-all-apply
                                        '(lambda ()
                                           (dcl-Calendar-SetCurSel Demo/Main/Day ~A))))"
                                date)
                        '() (choices-project)))
               "~A" date))
  (multiple-value-bind (value sent)
      (value-in-form "(list (dcl-Calendar-SetCurSel Demo/Main/Day '(2024 2 29))
                            (dcl-Month-SetRange Demo/Main/Day '(2024.0 1.0 1.0)
                                                '(2024 12 31)))"
                     '((:reply 1 (:ok t)) (:reply 2 (:ok t))) (choices-project))
    (is (equal '(t t) value))
    (is (equal '("Calendar-SetCurSel" ((2024 2 29))
                 "Calendar-SetRange" ((2024 1 1) (2024 12 31)))
               (loop for message in sent
                     when (eq (first message) :request)
                       append (nthcdr 5 message))))))

(test the-old-names-of-these-functions-work
  (loop for (alias . name) in clautolisp.autolisp-opendcl::*opendcl-function-aliases*
        do (is (assoc name clautolisp.autolisp-opendcl::*opendcl-functions*
                      :test #'string=)
               "~A" alias)))

(test the-qt-renderer-shows-choices
  (call-with-user
   '((:select "Main" "Opt" 2) (:key "Main" :down) (:double-click "Main" "Opt")
     (:day "Main" "Day" (2024 2 10)) (:day "Main" "Day" (2024 2 10))
     (:day "Main" "Days" (2024 3 7)) (:day "Main" "Days" (2024 3 9) t)
     (:tab "Main" "Strip" 1) (:click "Main" "Opt" 10 5)
     (:tab "Main" "Strip" 1)
     (:key "Main" :escape))
   (lambda ()
     (let ((said
             (with-output-to-string (*standard-output*)
               (evaluate
                (concatenate
                 'string *choices-handlers*
                 "(dcl-Project-Load project)
                  (setq range nil)
                  (defun c:Main#OnCancel (/) nil)
                  (defun c:SelChanging (index /)
                    (note (list 'leaving index))
                    (if (null range)            ; T the first time: stay there
                      (progn
                        (setq range
                          (list (dcl-Calendar-GetSelRangeStart Demo/Main/Days)
                                (dcl-Calendar-GetSelRangeEnd Demo/Main/Days)
                                (dcl-Calendar-GetCurSel Demo/Main/Days)
                                (dcl-TabStrip-GetCurSel Demo/Main/Strip)))
                        T)))
                  (defun c:Main#OnInitialize (/)
                    (dcl-OptionList-SetButtonEnabled Demo/Main/Opt 0 nil)
                    (dcl-Calendar-SetCurSel Demo/Main/Day '(2024 2 29))
                    (note (list
                      (dcl-Calendar-SetRange Demo/Main/Day '(2024 1 5) '(2024 12 5))
                      (dcl-Calendar-GetRangeStart Demo/Main/Day)
                      (dcl-Calendar-GetRangeEnd Demo/Main/Day)
                      (dcl-Calendar-GetRangeEnd Demo/Main/Days)
                      (dcl-Calendar-SetCurSel Demo/Main/Day '(2025 1 1))
                      (dcl-Calendar-GetCurSel Demo/Main/Day)
                      (dcl-Calendar-SetSelRange Demo/Main/Day '(2024 3 4) '(2024 3 5))
                      (dcl-Calendar-SetSelRange Demo/Main/Days '(2024 3 4) '(2024 3 11))
                      (dcl-Calendar-SetSelRange Demo/Main/Days '(2024 3 5) '(2024 3 4))
                      (length (dcl-Calendar-GetToday Demo/Main/Day))
                      (dcl-TabStrip-GetRowCount Demo/Main/Strip)
                      (mapcar '(lambda (n) (< 50 n 300))
                              (dcl-TabStrip-GetControlArea Demo/Main/Strip)))))
                  (dcl-Form-Show Demo/Main)")))))
       (is (string= "" said)))
     (is (equal "(T (2024 1 5) (2024 12 5) nil nil (2024 2 29) nil nil T 3 1 (T T))"
                (evaluate "(vl-prin1-to-string (car trace))")))
     (is (equal "((2024 3 7) (2024 3 9) nil 0)"
                (evaluate "(vl-prin1-to-string range)")))
     ;; Down goes to b, since a is disabled; a click on a does nothing
     (is (equal "((SEL 2 \"c\") (SEL 1 \"b\") TWICE (DAY (2024 2 10)) SELECT SELECT (LEAVING 0) (LEAVING 0) (TAB 1))"
                (evaluate "(vl-prin1-to-string (cdr trace))"))))
   (choices-project)))
