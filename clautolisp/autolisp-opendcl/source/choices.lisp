(in-package #:clautolisp.autolisp-opendcl)

;;;; choices.lisp -- the functions of calendars, option lists and tab strips.
;;;;
;;;; clautolisp holds the captions, the tooltips and the current button of an option
;;;; list, which are properties, and the captions of tabs. The renderer holds the
;;;; rest: the days of a calendar, the buttons that are disabled, the tabs that are
;;;; hidden. As in list-controls.lisp, this does what OpenDCL does where its
;;;; documentation says something else.

;;; Calendars. A date is a list, the year, the month and the day.

(defun leap-year-p (year)
  (and (zerop (mod year 4))
       (or (plusp (mod year 100)) (zerop (mod year 400)))))

(defun date-p (year month day)
  (and (<= 1753 year 9999)
       (<= 1 month 12)
       (<= 1 day (if (and (= month 2) (leap-year-p year))
                     29
                     (aref #(31 28 31 30 31 30 31 31 30 31 30 31) (1- month))))))

(defun take-date ()
  (need-argument)
  (let ((date (first *arguments*)))
    (unless (and (consp date)
                 (null (cdr (last date)))
                 (= 3 (length date))
                 (every #'realp date)
                 (apply #'date-p (mapcar #'truncate date)))
      (argument-error "a date, (YEAR MONTH DAY), is expected"))
    (mapcar #'truncate (pop *arguments*))))

(define-asking-function :calendar "GetCurSel" '())
(define-asking-function :calendar "GetMonthRangeEnd" '())
(define-asking-function :calendar "GetMonthRangeStart" '())
(define-asking-function :calendar "GetRangeEnd" '())
(define-asking-function :calendar "GetRangeStart" '())
(define-asking-function :calendar "GetSelRangeEnd" '())
(define-asking-function :calendar "GetSelRangeStart" '())
(define-asking-function :calendar "GetToday" '())
(define-asking-function :calendar "SetCurSel" (list (take-date)))
(define-asking-function :calendar "SetRange"
  (let ((low (take-date))) (list low (take-date))))
(define-asking-function :calendar "SetSelRange"
  (let ((start (take-date))) (list start (take-date))))

;;; Option lists

(defun captions (control)
  (control-value control "ButtonCaptionList"))

(define-list-function (control :option-list) "AddButton"
  (let ((new (take-strings)))
    (no-more-arguments)
    (put-value control "ButtonCaptionList" (append (captions control) new))
    (1- (length (captions control)))))

(define-list-function (control :option-list) "InsertButton"
  (let ((index (take-integer))
        (caption (take-string))
        (captions (captions control)))
    (no-more-arguments)
    (when (<= 0 index (length captions))
      (put-value control "ButtonCaptionList"
                 (append (subseq captions 0 index) (list caption)
                         (nthcdr index captions)))
      (autolisp-true-symbol))))

(define-list-function (control :option-list) "DeleteButton"
  (let ((index (take-integer))
        (captions (captions control)))
    (no-more-arguments)
    (when (< -1 index (length captions))
      (put-value control "ButtonCaptionList"
                 (append (subseq captions 0 index) (nthcdr (1+ index) captions)))
      (autolisp-true-symbol))))

(define-list-function (control :option-list) "Clear"
  (no-more-arguments)
  (put-value control "ButtonCaptionList" '())
  (autolisp-true-symbol))

(define-list-function (control :option-list) "GetButtonCaption"
  (let ((index (take-integer)))
    (no-more-arguments)
    (make-autolisp-string (or (and (<= 0 index) (nth index (captions control)))
                              ""))))

(define-list-function (control :option-list) "GetCount"
  (no-more-arguments)
  (length (captions control)))

(define-list-function (control :option-list) "GetCurSel"
  (no-more-arguments)
  (let ((index (or (control-value control "CurrentSelection") -1)))
    (and (<= 0 index) index)))

(define-list-function (control :option-list) "SetCurSel"
  (let ((index (take-integer)))
    (no-more-arguments)
    (put-value control "CurrentSelection" index)
    (autolisp-true-symbol)))

(define-list-function (control :option-list) "SetButtonTooltip"
  (let ((index (take-integer))
        (text (take-string))
        (tips (control-value control "ButtonToolTipList")))
    (no-more-arguments)
    (when (< -1 index (length (captions control)))
      (put-value control "ButtonToolTipList"
                 (loop for i from 0 below (max (length tips) (1+ index))
                       collect (cond ((= i index) text)
                                     ((nth i tips))
                                     (t ""))))
      (autolisp-true-symbol))))

(define-asking-function :option-list "SetButtonEnabled"
  (let ((index (take-integer))) (list index (take-optional-flag t))))
(define-asking-function :option-list "GetTopIndex" '())
(define-asking-function :option-list "SetTopIndex" (list (take-integer)))

;;; Tab strips. The functions that make another tab current call the handler of
;;; Changed.

(define-asking-function :tab-strip "GetControlArea" '())
(define-asking-function :tab-strip "GetCurSel" '())
(define-asking-function :tab-strip "GetRowCount" '())

(define-list-function (control :tab-strip) "SetCurSel"
  (let ((index (take-integer)))
    (no-more-arguments)
    (when (ask-renderer control "TabStrip-SetCurSel" (list index))
      ;; even when it is already current
      (call-handler control "Changed" (list index))
      (autolisp-true-symbol))))

(defun show-tab (control function index)
  "Have the renderer do FUNCTION, which returns the tab that has become current."
  (let ((new (ask-renderer control function (list index))))
    (when new (call-handler control "Changed" (list new)))
    (autolisp-true-symbol)))

(define-list-function (control :tab-strip) "HideTab"
  (let ((index (take-integer)))
    (no-more-arguments)
    (show-tab control "TabStrip-HideTab" index)))

(define-list-function (control :tab-strip) "ShowTab"
  (let ((index (take-integer)))
    (no-more-arguments)
    (show-tab control "TabStrip-ShowTab" index)))

(define-list-function (control :tab-strip) "SetTabCaption"
  (let ((index (take-integer))
        (text (take-string))
        (captions (control-value control "TabCaptionList")))
    (no-more-arguments)
    (when (< -1 index (length captions))
      (put-value control "TabCaptionList"
                 (append (subseq captions 0 index) (list text)
                         (nthcdr (1+ index) captions)))
      (autolisp-true-symbol))))
