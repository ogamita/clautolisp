;;;; list-views-tests.lisp -- list views: what their functions do, what the
;;;; renderer is told, and the same with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun list-views-project ()
  "Main has a table, Table; one where several rows can be selected, whose labels
can be edited, Many; one that is sorted, Sort; and icons, Icons."
  (flet ((view (id name style &rest properties)
           (control 26 id
                    (apply #'list* (name-property name)
                           (integer-property "ListViewStyle" style)
                           properties)
                    :images (images 3 16 15 :mask t))))
    (project
     (list
      (form 0 "main" "" -1
            (list
             (control 1 1 (list (name-property "Main")
                                (integer-property "Width" 600)
                                (integer-property "Height" 400)
                                (event "Initialize" "c:Main#OnInitialize")))
             (view 2 "Table" 3
                   (flag-property "ColumnHeader" t)
                   (flag-property "FullRowSelect" t)
                   (flag-property "MultipleSelection" nil)
                   (event "Clicked" "c:Main/Table#OnClicked")
                   (event "DblClicked" "c:Main/Table#OnDblClicked")
                   (event "RightClick" "c:Main/Table#OnRightClick")
                   (event "ColumnClick" "c:Main/Table#OnColumnClick")
                   (placed 0 0 300 200))
             (view 3 "Many" 3
                   (flag-property "ColumnHeader" t)
                   (flag-property "MultipleSelection" t)
                   (flag-property "EditLabels" t)
                   (event "BeginLabelEdit" "c:Main/Many#OnBeginLabelEdit")
                   (event "EndLabelEdit" "c:Main/Many#OnEndLabelEdit")
                   (placed 300 0 300 200))
             (view 4 "Sort" 3
                   (integer-property "Sorting" 2)
                   (placed 0 200 300 200))
             (view 5 "Icons" 0 (placed 300 200 300 200)))))
     '())))

(defmacro views-give (value program)
  "PROGRAM runs once t, a table with three columns, m and s, with one, and i, with
icons, are there."
  `(is (equal ',value
              (value-in-form
               (concatenate
                'string
                "(setq a Demo/Main/Table m Demo/Main/Many s Demo/Main/Sort
                       i Demo/Main/Icons)
                 (dcl-ListView-AddColumns a
                   '((\"Name\" 0 80) (\"Size\" 2 50 1) (\"Kind\")))
                 (dcl-ListView-AddColumns m '(\"Name\" 0 100))
                 (dcl-ListView-AddColumns s '((\"Name\" 0 100)))"
                ,program)
               '() (list-views-project)))))

(test rows-come-in-several-ways
  (views-give (0 1 2 t 4 (("b" "" "") ("one" "1" "x") ("two" "2" "") ("a" "" "c"))
                 1 -1 0 nil)
              "(list (dcl-ListView-AddItem a 1 \"one\" \"1\" \"x\")
                     (dcl-ListView-AddItem a '(\"two\" \"2\"))
                     (dcl-ListView-AddString a \"a\\t\\tc\")
                     (dcl-ListView-InsertItem a 0 '(2 \"b\"))
                     (dcl-ListView-GetCount a)
                     (mapcar '(lambda (n) (dcl-ListView-GetRowItems a n)) '(0 1 2 3))
                     (dcl-ListView-GetItemImage a 1)
                     (dcl-ListView-GetItemImage a 1 1)
                     ;; an item that says nothing of its image
                     (dcl-ListView-GetItemImage a 3)
                     (dcl-ListView-InsertItem a -1 \"no\"))")
  (views-give (0 ("x" "y") 1 ("" "z") 0 (""))
              "(dcl-ListView-DeleteColumn a 2)
               (list (dcl-ListView-AddString a \",x,y,\" \",\")
                     (dcl-ListView-GetRowItems a 0)
                     (dcl-ListView-AddString a \",,z\" \",\")
                     (dcl-ListView-GetRowItems a 1)
                     (dcl-ListView-AddString m \"\")
                     (dcl-ListView-GetRowItems m 0))")
  (views-give (t 2 ("c" "d") ("1" "") 2 -1 0 t 0 nil)
              "(dcl-ListView-AddItem a \"old\")
               (list (dcl-ListView-FillList a '((\"c\" 2 \"1\" \"k\" 0) (\"d\")))
                     (dcl-ListView-GetCount a)
                     (dcl-ListView-GetColumnItems a 0)
                     (dcl-ListView-GetColumnItems a 1)
                     (dcl-ListView-GetItemImage a 0)
                     (dcl-ListView-GetItemImage a 0 1)
                     (dcl-ListView-GetItemImage a 0 2)
                     (dcl-ListView-FillList a nil)
                     (dcl-ListView-GetCount a)
                     (dcl-ListView-GetColumnItems a 0))"))

(test cells-change
  (views-give (t "B" t "3" nil "" t 2 t 1 "3" t 77 0 nil 0)
              "(dcl-ListView-FillList a '((\"a\") (\"b\" 1)))
               (list (dcl-ListView-SetItemText a 1 \"B\")
                     (dcl-ListView-GetItemText a 1)
                     (dcl-ListView-SetItemText a 0 2 \"3\")
                     (dcl-ListView-GetItemText a 0 2)
                     (dcl-ListView-SetItemText a 5 \"no\")
                     (dcl-ListView-GetItemText a 5)
                     (dcl-ListView-SetItemImage a 0 2)
                     (dcl-ListView-GetItemImage a 0)
                     (dcl-ListView-SetItemImage a 0 2 1)
                     (dcl-ListView-GetItemImage a 0 2)
                     (dcl-ListView-GetItemText a 0 2)
                     (dcl-ListView-SetItemData a 1 77)
                     (dcl-ListView-GetItemData a 1)
                     (dcl-ListView-GetItemData a 0)
                     (dcl-ListView-SetItemData a 5 1)
                     (dcl-ListView-GetItemData a 5))"))

(test rows-go-and-the-selection-follows
  (views-give (-1 0 t (1) 1 2 t (0) 0 t -1 0 nil)
              "(dcl-ListView-FillList a '((\"a\") (\"b\") (\"c\")))
               (list (dcl-ListView-GetCurSel a)
                     (dcl-ListView-GetSelCount a)
                     (progn (dcl-ListView-SetCurSel a 2) (dcl-ListView-SetCurSel a 1))
                     (dcl-ListView-GetSelectedNths a)
                     (dcl-ListView-GetCurSel a)
                     (progn (dcl-ListView-InsertItem a 0 \"z\")
                            (dcl-ListView-GetCurSel a))
                     (dcl-ListView-DeleteItems a '(1 0))
                     (dcl-ListView-GetSelectedNths a)
                     (dcl-ListView-GetCurSel a)
                     (dcl-ListView-DeleteItem a 0)
                     (dcl-ListView-GetCurSel a)
                     (dcl-ListView-GetSelCount a)
                     (dcl-ListView-DeleteItem a 1))")
  (views-give ((0 2) ("a" "c") 0 (0) t nil -1 t 0)
              "(dcl-ListView-FillList m '((\"a\") (\"b\") (\"c\")))
               (dcl-ListView-SetCurSel m 2)
               (dcl-ListView-SetCurSel m 0)
               (list (dcl-ListView-GetSelectedNths m)
                     (dcl-ListView-GetSelectedItems m)
                     (dcl-ListView-GetCurSel m)
                     (progn (dcl-ListView-DeleteItems m 2 1)
                            (dcl-ListView-GetSelectedNths m))
                     (dcl-ListView-SetCurSel m -1)
                     (dcl-ListView-GetSelectedNths m)
                     (dcl-ListView-GetCurSel m)
                     (dcl-ListView-Clear m)
                     (dcl-ListView-GetCount m))"))

(test list-views-are-sorted
  ;; text in the order of its characters; the data stay where they are
  (views-give (t ("B" "a" "c") ("9" "10" "x") (1) (7 0 0) t ("c" "a" "B")
                 t ("x" "9" "10") t ("10" "9" "x") nil)
              "(dcl-ListView-FillList a
                 '((\"c\" \"x\") (\"B\" \"9\") (\"a\" \"10\")))
               (dcl-ListView-SetItemData a 0 7)
               (dcl-ListView-SetCurSel a 2)
               (list (dcl-ListView-SortTextItems a 0)
                     (dcl-ListView-GetColumnItems a 0)
                     (dcl-ListView-GetColumnItems a 1)
                     (dcl-ListView-GetSelectedNths a)
                     (mapcar '(lambda (n) (dcl-ListView-GetItemData a n)) '(0 1 2))
                     (dcl-ListView-SortTextItems a 0 nil)
                     (dcl-ListView-GetColumnItems a 0)
                     (dcl-ListView-SortNumericItems a 1)
                     (dcl-ListView-GetColumnItems a 1)
                     (dcl-ListView-SortNumericItems a 1 nil)
                     (dcl-ListView-GetColumnItems a 1)
                     (dcl-ListView-SortTextItems a 3))")
  (views-give (0 0 1 ("a" "B" "c") ("p" "Q" "r"))
              "(list (dcl-ListView-AddItem s \"c\")
                     (dcl-ListView-AddItem s \"a\")
                     (progn (dcl-ListView-InsertItem s 0 \"B\")
                            (dcl-ListView-AddItem s \"b\")
                            (dcl-ListView-DeleteItem s 2)
                            1)
                     (dcl-ListView-GetColumnItems s 0)
                     (progn (dcl-ListView-FillList s '((\"r\") (\"p\") (\"Q\")))
                            (dcl-ListView-GetColumnItems s 0)))"))

(test list-views-have-columns
  (views-give (3 1 -1 t 0 nil t 2 ("1" "2") t 1 ("a") nil nil 1 ("x") nil)
              "(dcl-ListView-FillList a '((\"a\" \"1\" \"2\")))
               (list (dcl-ListView-GetColumnCount a)
                     (dcl-ListView-GetColumnImage a 1)
                     (dcl-ListView-GetColumnImage a 2)
                     (dcl-ListView-SetColumnImage a 2 0)
                     (dcl-ListView-GetColumnImage a 2)
                     (dcl-ListView-GetColumnImage a 3)
                     (dcl-ListView-DeleteColumn a 0)
                     (dcl-ListView-GetColumnCount a)
                     (dcl-ListView-GetRowItems a 0)
                     (progn (dcl-ListView-AddItem m \"a\")
                            (dcl-ListView-AddColumns m '((\"B\") (\"C\")))
                            (dcl-ListView-DeleteColumns m '(1 2)))
                     (dcl-ListView-GetColumnCount m)
                     (dcl-ListView-GetRowItems m 0)
                     (dcl-ListView-SetColumnWidth m 1 20)
                     ;; icons have none
                     (dcl-ListView-AddColumns i '((\"B\")))
                     (dcl-ListView-GetColumnCount i)
                     (progn (dcl-ListView-AddItem i \"x\" \"y\")
                            (dcl-ListView-GetRowItems i 0))
                     (dcl-ListView-SortTextItems i 0))"))

(test the-renderer-gets-rows-and-columns
  (multiple-value-bind (value sent)
      (value-in-form "(dcl-ListView-AddColumns Demo/Main/Table
                        '((\"A\") (\"B\" 2 50 1)))
                      (dcl-ListView-AddItem Demo/Main/Table 1 \"x\" \"y\")
                      (dcl-ListView-AddItem Demo/Main/Table \"z\")
                      (dcl-ListView-SetCurSel Demo/Main/Table 1)"
                     '() (list-views-project))
    (is (eq t value))
    (is (equal '(("Rows" ((("x" 1) ("y" -1)) (("z" -1))))
                 ("Columns" (("A" 1 nil -1) ("B" 2 50 1)))
                 ("Selection" (1))
                 ("SelectionMark" 1))
               (loop for message in sent
                     when (and (eq (first message) :property-set)
                               (eql (third message) 2))
                       collect (last message 2))))))

(test a-list-view-is-empty-when-its-form-opens-again
  (call-with-opendcl
   '((:form-closed 1 2 (0 0)) (:form-closed 2 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project) (setq counts nil)
                (defun c:Main#OnInitialize (/ a)
                  (setq a Demo/Main/Table)
                  (dcl-ListView-AddColumns a '((\"A\")))
                  (dcl-ListView-AddItem a \"x\")
                  (dcl-ListView-SetCurSel a 0)
                  (setq counts (cons (list (dcl-ListView-GetCount a)
                                           (dcl-ListView-GetColumnCount a)
                                           (dcl-ListView-GetSelCount a))
                                     counts)))
                (dcl-Form-Show Demo/Main) (dcl-Form-Show Demo/Main)")
     (is (equal '((1 1 1) (1 1 1)) (evaluate "counts"))))
   (list-views-project)))

(test wrong-arguments-of-list-views
  (loop for (program part)
          in '(("AddColumns a '((\"A\" 3))" "from 0 to 2")
               ("AddColumns a '((\"A\" 0 1 2 3))" "too many")
               ("AddColumns a 3" "a list of lists")
               ("AddItem a 1" "too few")
               ("AddItem a '(1 2)" "a string")
               ("AddItem a \"x\" 3" "a string or a list")
               ("FillList a '(3)" "a list of lists")
               ("FillList a '((3))" "a string")
               ("DeleteItems a '(\"x\")" "an integer")
               ("Arrange a 4" "from 0 to 3")
               ("GetCount Demo/Main" "is not a list view"))
        for message = (value-in-form
                       (format nil "(setq a Demo/Main/Table)
                                    (vl-catch-all-error-message
                                     (vl-catch-all-apply
                                      '(lambda () (dcl-ListView-~A))))"
                               program)
                       '() (list-views-project))
        do (is (and (stringp message) (search part message))
               "~A: ~S" program message)))

;;; With the real renderer

(test the-qt-renderer-shows-a-list-view
  (call-with-user
   '((:cell "Main" "Table" 1 2) (:cell "Main" "Table" 0 0 :double)
     (:header "Main" "Table" 1) (:header "Main" "Table" 1 70)
     (:cell "Main" "Many" 0 0) (:cell "Main" "Many" 2 0 :control)
     (:cell "Main" "Table" 2 1 :right)
     (:type "Main" "Many" "new") (:key "Main" :enter)
     (:key "Main" :enter))
   (lambda ()
     (let ((said
             (with-output-to-string (*standard-output*)
               (evaluate
                "(setq trace nil)
                 (defun note (x) (setq trace (append trace (list x))))
                 (defun c:Main#OnInitialize (/ a m)
                   (setq a Demo/Main/Table m Demo/Main/Many)
                   (dcl-ListView-AddColumns a
                     '((\"Name\" 0 80) (\"Size\" 2 50 1) (\"Kind of thing\")))
                   (dcl-ListView-FillList a
                     '((\"a\" 0 \"1\" \"k\") (\"b\" \"2\" \"l\") (\"c\")))
                   (dcl-ListView-AddColumns m '((\"Name\" 0 100)))
                   (dcl-ListView-FillList m '((\"x\") (\"y\") (\"z\")))
                   (note (list (dcl-ListView-GetColumnWidth a 0)
                               (< 20 (dcl-ListView-GetColumnWidth a 2))
                               (< 0 (dcl-ListView-CalcColumnWidth a \"wide\"))
                               (dcl-ListView-Arrange a 0))))
                 (defun c:Main/Table#OnClicked (row column / a)
                   (setq a Demo/Main/Table)
                   (note (list row column (dcl-ListView-GetCurSel a)
                               (dcl-ListView-GetSelectedItems a)
                               (dcl-ListView-HitPointTest a 5 190))))
                 (defun c:Main/Table#OnDblClicked (row column /)
                   (note (list 'double row column)))
                 (defun c:Main/Table#OnRightClick (row column /)
                   (note (list 'right row column
                               (dcl-ListView-StartLabelEdit Demo/Main/Many 1))))
                 (defun c:Main/Table#OnColumnClick (column /)
                   (note (list 'column column))
                   (note (list (dcl-ListView-CancelLabelEdit Demo/Main/Many)
                               (dcl-ListView-StartLabelEdit Demo/Main/Table 0))))
                 (defun c:Main/Many#OnBeginLabelEdit (row /) (note (list 'begin row
                               (dcl-ListView-GetSelectedNths Demo/Main/Many))))
                 (defun c:Main/Many#OnEndLabelEdit (text row /)
                   (note (list text row (dcl-ListView-GetItemText Demo/Main/Many row)
                               (dcl-ListView-GetColumnWidth Demo/Main/Table 1))))
                 (dcl-Form-Show Demo/Main)"))))
       (is (string= "" said)))
     (is (equal (format nil "((80 T T T) (1 2 1 (\"b\") nil) (DOUBLE 0 0) (COLUMN 1) (nil T) ~
(RIGHT 2 1 T) (BEGIN 1 (0 2)) (\"new\" 1 \"new\" 70))")
                (evaluate "(vl-prin1-to-string trace)"))))
   (list-views-project)))

(test a-list-view-the-renderer-resized-has-its-new-width
  (call-with-opendcl
   '((:property-changed 1 2 "Width" 432) (:event 1 2 "Clicked" (0 0))
     (:form-closed 1 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project)
                (defun c:Main/Table#OnClicked (row column /)
                  (setq seen (dcl-Control-GetWidth Demo/Main/Table)))
                (dcl-Form-Show Demo/Main)")
     (is (equal 432 (evaluate "seen"))))
   (list-views-project)))
