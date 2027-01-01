;;;; list-controls-tests.lisp -- combo boxes and list boxes: what their functions
;;;; do to the items and the selection, what the renderer is told, and the same
;;;; with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun texts-property (name &rest texts)
  (property (property-number name) 11 (u 4 (length texts)) (mapcar #'wide texts)))

(defun list-control (type id name &rest properties)
  "The last of PROPERTIES is a list of them."
  (control type id (apply #'list* (name-property name) properties)))

(defun lists-project ()
  "A project Demo: the modal dialog Main, with a combo box where the user can
type, Edit; one where not, Pick; a list box for one item, One; one for several,
Many; and one whose items are sorted, Sort."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 9 2 "Edit"
                         (integer-property "ComboBoxStyle" 0)
                         (texts-property "List" "red" "Green" "blue")
                         (text-property "Text" "green")
                         (event "SelChanged" "c:Main/Edit#OnSelChanged")
                         (event "EditChanged" "c:Main/Edit#OnEditChanged")
                         (placed 10 10 100 22))
           (list-control 9 3 "Pick"
                         (integer-property "ComboBoxStyle" 2)
                         (text-property "Text" "")
                         (event "DropDown" "c:Main/Pick#OnDropDown")
                         (event "SelChanged" "c:Main/Pick#OnSelChanged")
                         (placed 120 10 100 22))
           (list-control 10 4 "One"
                         (texts-property "List" "a1" "b1" "a2" "b2")
                         (event "SelChanged" "c:Main/One#OnSelChanged")
                         (event "DblClicked" "c:Main/One#OnDblClicked")
                         (placed 10 40 100 60))
           (list-control 10 5 "Many"
                         (integer-property "SelectionStyle" 1)
                         (texts-property "List" "a" "b" "c" "d")
                         (event "SelChanged" "c:Main/Many#OnSelChanged")
                         (placed 120 40 100 60))
           (list-control 10 6 "Sort"
                         (flag-property "Sorted" t)
                         (texts-property "List" "pear" "Apple" "fig")
                         (placed 10 110 100 60)))))
   '()))

(defun value-in-form (program &optional (messages '()) (project (lists-project)))
  "The value of PROGRAM, run by the Initialize handler of Main: the functions of
the controls want an active form. Second value: what the renderer was sent."
  (let ((value nil) (sent nil))
    (call-with-opendcl
     (append messages '((:form-closed 1 2 (0 0))))
     (lambda ()
       (evaluate "(dcl-Project-Load project)")
       (evaluate (format nil "(defun c:Main#OnInitialize (/) (setq result (progn ~A)))
                              (dcl-Form-Show Demo/Main)" program))
       (setf value (evaluate "result")
             sent (renderer-messages)))
     project)
    (values value sent)))

(defun sent-to (messages control name)
  "The values that MESSAGES give to the property NAME of the control CONTROL."
  (loop for message in messages
        when (and (eq (first message) :property-set)
                  (eql (third message) control)
                  (string= (fourth message) name))
          collect (fifth message)))

(defmacro gives (value program)
  `(is (equal ',value (value-in-form ,program))))

(test items-are-added-inserted-and-removed
  (gives (3 4 6 6 ("red" "Green" "blue" "x" "y" "z") "y" "" "")
         "(setq c Demo/Main/Edit)
          (list (dcl-ComboBox-AddString c \"x\")
                (dcl-ComboBox-AddList c (list \"y\"))
                (1+ (dcl-ComboBox-AddString c \"z\"))
                (dcl-ComboBox-GetCount c)
                (dcl-Control-GetList c)
                (dcl-ComboBox-GetLBText c 4)
                (dcl-ComboBox-GetLBText c 6)
                (dcl-ComboBox-GetLBText c -1))")
  (gives (t t nil "a1" t nil ("0" "b1" "a2" "b2" "end"))
         "(setq c Demo/Main/One)
          (list (dcl-ListBox-InsertString c 0 \"0\")
                (dcl-ListBox-InsertString c -1 \"end\")
                (dcl-ListBox-InsertString c 7 \"no\")
                ;; names only old programs use
                (dcl-ListBox-GetText c 1)
                (dcl_ListBox_DeleteString c 1)
                (dcl-ListBox-DeleteItem c 5)
                (dcl-Control-GetList c))")
  ;; nothing added to nothing
  (gives (t nil 0 1)
         "(list (dcl-ListBox-Clear Demo/Main/One)
                (dcl-ListBox-AddList Demo/Main/One nil)
                (dcl-ListBox-GetCount Demo/Main/One)
                (dcl-ListBox-AddList Demo/Main/One '(\"p\" \"q\")))"))

(test the-selection-follows-its-item
  (gives (-1 t 2 3 2 nil t -1 nil -1)
         "(setq c Demo/Main/One)
          (list (dcl-ListBox-GetCurSel c)
                (dcl-ListBox-SetCurSel c 2)
                (dcl-ListBox-GetCurSel c)
                (progn (dcl-ListBox-InsertString c 1 \"new\") (dcl-ListBox-GetCurSel c))
                (progn (dcl-ListBox-DeleteItem c 0) (dcl-ListBox-GetCurSel c))
                (dcl-ListBox-IsItemSelected c 1)
                (dcl-ListBox-DeleteItem c 2)
                (dcl-ListBox-GetCurSel c)
                (dcl-ListBox-SetCurSel c 9)
                (progn (dcl-ListBox-SetCurSel c 0)
                       (dcl-ListBox-AddString c \"forgets it\")
                       (dcl-ListBox-GetCurSel c)))"))

(test the-text-of-a-combo-box-goes-with-its-selection
  ;; it begins with the item its Text names, and finds it again
  (gives (1 "Green" 1 t "blue" "blue" t "" -1 nil)
         "(setq c Demo/Main/Edit)
          (list (dcl-ComboBox-GetCurSel c)
                (dcl-ComboBox-GetEBText c)
                (progn (dcl-ComboBox-AddString c \"x\") (dcl-ComboBox-GetCurSel c))
                (dcl-ComboBox-SetCurSel c 2)
                (dcl-Control-GetText c)
                (dcl-ComboBox-GetEBText c)
                (dcl-ComboBox-SetCurSel c -1)
                (dcl-Control-GetText c)
                (dcl-ComboBox-GetCurSel c)
                (dcl-ComboBox-SetCurSel c 4))")
  (gives (0 "red" "pink" -1 "pink")
         "(setq c Demo/Main/Edit)
          (dcl-Control-SetText c \"RED\")
          (append (list (dcl-ComboBox-GetCurSel c) (dcl-Control-GetText c))
                  (progn (dcl-Control-SetText c \"pink\")
                         (list (dcl-Control-GetText c)
                               (dcl-ComboBox-GetCurSel c)
                               (dcl-ComboBox-GetEBText c))))")
  ;; no edit box: only an item can be seen
  (gives ("pink" "" "")
         "(setq c Demo/Main/Pick)
          (dcl-Control-SetText c \"pink\")
          (list (dcl-Control-GetText c)
                (dcl-ComboBox-GetEBText c)
                (progn (dcl-ComboBox-AddList c '(\"a\" \"b\"))
                       (dcl-ComboBox-SetCurSel c 0)
                       (dcl-ComboBox-DeleteItem c 0)
                       (dcl-Control-GetText c)))"))

(test items-are-found-from-a-place-and-round
  (gives (0 2 0 0 -1 1 -1 0 2 0 -1 0)
         "(setq c Demo/Main/One)
          (list (dcl-ListBox-FindString c \"A\")
                (dcl-ListBox-FindString c \"a\" 0)
                (dcl-ListBox-FindString c \"a\" 2)
                (dcl-ListBox-FindString c \"a\" 99)
                (dcl-ListBox-FindString c \"c\")
                (dcl-ListBox-FindStringExact c \"B1\")
                (dcl-ListBox-FindStringExact c \"b\")
                ;; from what is selected when nothing else is said
                (dcl-ListBox-SelectString c \"a\")
                (dcl-ListBox-SelectString c \"a\")
                (dcl-ListBox-SelectString c \"a\" 3)
                (dcl-ListBox-SelectString c \"z\")
                (dcl-ListBox-GetCurSel c))"))

(test several-items-are-selected
  (gives (t t (1 2 3) 3 t (1 3) ("b" "d") t nil 2 t nil 0 nil)
         "(setq c Demo/Main/Many)
          (list (dcl-ListBox-SelectItem c 3)
                (dcl-ListBox-SelItemRange c 1 2 T)
                (dcl-ListBox-GetSelectedNths c)
                (dcl-ListBox-GetSelCount c)
                (dcl-ListBox-SelectItem c 2 nil)
                (dcl-ListBox-GetSelectedNths c)
                (dcl-ListBox-GetSelectedItems c)
                (dcl-ListBox-IsItemSelected c 3)
                (dcl-ListBox-IsItemSelected c 2)
                (progn (dcl-ListBox-SelectString c \"b\") (dcl-ListBox-GetSelCount c))
                (dcl-ListBox-SelItemRange c 0 9 nil)
                (dcl-ListBox-SelectItem c 4)
                (dcl-ListBox-GetSelCount c)
                (dcl-ListBox-SetCurSel c 1))")
  ;; where one item can be selected
  (gives (nil nil -1 ("b1") nil)
         "(setq c Demo/Main/One)
          (dcl-ListBox-SetCurSel c 1)
          (list (dcl-ListBox-SelectItem c 2)
                (dcl-ListBox-SelItemRange c 0 1 T)
                (dcl-ListBox-GetSelCount c)
                (dcl-ListBox-GetSelectedItems c)
                (dcl-ListBox-GetSelectedNths c))"))

(test data-go-with-their-items
  (gives (0 -1 t nil 7 7 (0 0 7 0 0) 0)
         "(setq c Demo/Main/One)
          (list (dcl-ListBox-GetItemData c 0)
                (dcl-ListBox-GetItemData c 4)
                (dcl-ListBox-SetItemData c 1 7)
                (dcl-ListBox-SetItemData c 4 7)
                (dcl-ListBox-GetItemData c 1)
                (progn (dcl-ListBox-InsertString c 0 \"new\")
                       (dcl-ListBox-GetItemData c 2))
                (dcl-Control-GetItemData c)
                (progn (dcl-ListBox-DeleteItem c 2)
                       (dcl-ListBox-GetItemData c 2)))"))

(test sorted-items-are-sorted-with-their-data
  (gives (("Apple" "fig" "pear") 3 ("Apple" "Banana" "fig" "pear") 5 "zzz")
         "(setq c Demo/Main/Sort)
          (list (dcl-Control-GetList c)
                (progn (dcl-ListBox-SetItemData c 2 5)
                       (dcl-ListBox-AddString c \"Banana\"))
                (dcl-Control-GetList c)
                (dcl-ListBox-GetItemData c 3)
                ;; InsertString does not sort
                (progn (dcl-ListBox-InsertString c 0 \"zzz\")
                       (dcl-ListBox-GetItemText c 0)))"))

(test a-folder-fills-a-list
  (uiop:with-temporary-file (:pathname file :type "txt" :prefix "opendcl")
    (let ((name (file-namestring file)))
      (is (equal (list t name)
                 (value-in-form
                  (format nil "(list (dcl-ListBox-Dir Demo/Main/One ~S ~S)
                                     (dcl-ListBox-GetItemText Demo/Main/One 0))"
                          (substitute #\/ #\\ (uiop:native-namestring
                                               (uiop:pathname-directory-pathname file)))
                          name))))))
  (gives (t 0 nil)
         "(list (dcl-ListBox-Dir Demo/Main/One \"/no/such/folder\")
                (dcl-ListBox-GetCount Demo/Main/One)
                (dcl-ComboBox-Dir Demo/Main/Edit \"/no/such/folder\"))"))

(test the-renderer-gets-a-list-once
  (multiple-value-bind (value sent)
      (value-in-form "(dcl-ListBox-Clear Demo/Main/One)
                      (repeat 100 (dcl-ListBox-AddString Demo/Main/One \"x\"))
                      (dcl-ListBox-SetCurSel Demo/Main/One 3)")
    (is (eq t value))
    (is (equal (list (make-list 100 :initial-element "x"))
               (sent-to sent 4 "List")))
    (is (equal '((3)) (sent-to sent 4 "Selection")))
    ;; what is selected at first, what is sorted; nothing for the others
    (is (equal '((1)) (sent-to sent 2 "Selection")))
    (is (equal '(("Apple" "fig" "pear")) (sent-to sent 6 "List")))
    (is (null (sent-to sent 5 "List")))
    (is (null (sent-to sent 5 "Selection")))
    (is (equal '(:form-show 1) (find :form-show sent :key #'first)))
    (is (< (position 4 sent :key (lambda (m) (and (eq (first m) :property-set)
                                                  (third m))))
           (position :form-show sent :key #'first)))))

(test the-renderer-answers-what-it-alone-knows
  (multiple-value-bind (value sent)
      (value-in-form "(list (dcl-ListBox-SetTopIndex Demo/Main/One 2)
                            (dcl-ComboBox-GetEditSel Demo/Main/Edit)
                            (dcl-ListBox-GetCurSel Demo/Main/Many))"
                     '((:reply 1 (:ok t)) (:reply 2 (:ok (3 1))) (:reply 3 (:ok 2))))
    (is (equal '(t (3 1) 2) value))
    (is (equal '((:request 1 :call 1 4 "ListBox-SetTopIndex" (2))
                 (:request 2 :call 1 2 "ComboBox-GetEditSel" nil)
                 (:request 3 :call 1 5 "ListBox-GetFocusIndex" nil))
               (remove :request sent :key #'first :test-not #'eq)))))

(test the-functions-of-lists-refuse-other-controls
  (call-with-opendcl
   :none
   (lambda ()
     (evaluate "(dcl-Project-Load project)")
     (is (search "is not active"
                 (error-of "(dcl-ComboBox-GetCount \"Demo\" \"Main\" \"Edit\")")))
     (is (search "is not a list box"
                 (error-of "(dcl-ListBox-GetCount \"Demo\" \"Main\" \"Edit\")")))
     (is (search "not a value for List"
                 (error-of "(dcl-Control-SetList \"Demo\" \"Main\" \"Edit\" '(\"a\" 1))")))
     ;; the property is there all the same
     (is (equal '("red" "Green" "blue")
                (evaluate "(dcl-Control-GetList \"Demo\" \"Main\" \"Edit\")"))))
   (lists-project)))

(test the-qt-renderer-shows-lists
  (call-with-user
   '((:select "Main" "Edit" 0) (:type "Main" "Edit" "ab")
     (:drop "Main" "Pick") (:wait 200) (:select "Main" "Pick" 1)
     (:select "Main" "One" 3) (:double-click "Main" "One")
     ;; the program sees the first choice before the second is made
     (:select "Main" "Many" 0) (:wait 200) (:select "Main" "Many" 2 t)
     (:key "Main" :enter))
   (lambda ()
     (evaluate "(setq trace nil)
                (defun note (x) (setq trace (cons x trace)))
                (defun c:Main/Edit#OnSelChanged (index text /)
                  (note (list index text (dcl-ComboBox-GetCurSel Demo/Main/Edit))))
                (defun c:Main/Edit#OnEditChanged (text /)
                  (note (list text (dcl-ComboBox-GetCurSel Demo/Main/Edit))))
                (defun c:Main/Pick#OnDropDown (/)
                  (dcl-ComboBox-Clear Demo/Main/Pick)
                  (dcl-ComboBox-AddList Demo/Main/Pick '(\"p\" \"q\")))
                (defun c:Main/Pick#OnSelChanged (index text /) (note (list index text)))
                (defun c:Main/One#OnSelChanged (index text /) (note (list index text)))
                (defun c:Main/One#OnDblClicked (/)
                  (note (dcl-ListBox-GetSelectedItems Demo/Main/One)))
                (defun c:Main/Many#OnSelChanged (count text /)
                  (note (list count text (dcl-ListBox-GetSelectedNths Demo/Main/Many)
                              (dcl-ListBox-GetCurSel Demo/Main/Many))))
                (defun c:Main#OnInitialize (/)
                  (dcl-ListBox-SetTopIndex Demo/Main/One 1)
                  (note (dcl-ListBox-GetTopIndex Demo/Main/One)))")
     (is (eql 1 (evaluate "(dcl-Form-Show Demo/Main)")))
     (is (equal '(1 (0 "red" 0) ("a" -1) ("ab" -1) (1 "q") (3 "b2") ("b2")
                  (1 "" (0) 0) (2 "" (0 2) 2))
                (evaluate "(reverse trace)")))
     ;; what the user chose outlives the form, in the properties
     (is (equal '("ab" "q")
                (evaluate "(list (dcl-Control-GetText \"Demo\" \"Main\" \"Edit\")
                                 (dcl-Control-GetText \"Demo\" \"Main\" \"Pick\"))"))))
   (lists-project)))

;;; The combo boxes that show things of the CAD

(defun cad-combos-project (&rest more)
  "Main has a combo box of each of these styles, named after what it shows. Each of
MORE is one more: a list of a name, a style and a text."
  (project
   (list
    (form 0 "main" "" -1
          (cons (control 1 1 (list (name-property "Main")
                                   (integer-property "Width" 300)
                                   (integer-property "Height" 300)
                                   (event "Initialize" "c:Main#OnInitialize")))
                (loop for (name style text)
                        in (append more '(("Arrow" 3 "")
                                                 ("Colour" 4 "green")
                                                 ("Weight" 5 "") ("Plotter" 10 "")
                                                 ("Folder" 12 "") ("Layer" 13 "0")
                                                 ("Linetype" 14 "")))
                      for id from 2
                      collect (list-control
                               9 id name
                               (integer-property "ComboBoxStyle" style)
                               (flag-property "Sorted" t)
                               (text-property "Text" text)
                               (event "SelChanged" "c:Main#OnSelChanged")
                               (placed 10 (* 30 id) 200 22))))))
   '()))

(defun cad-combos-value (program)
  (value-in-form program '() (cad-combos-project)))

(test colours-and-lineweights-are-there
  (is (equal '(9 "ByLayer" 256 3 4 nil t 9 "Color 156" 156 4 nil)
             (cad-combos-value
              "(setq c Demo/Main/Colour)
               (list (dcl-ComboBox-GetCount c)
                     (dcl-ComboBox-GetLBText c 0)
                     (dcl-ComboBox-GetItemData c 0)
                     (dcl-ComboBox-GetItemData c (dcl-ComboBox-GetCurSel c))
                     (dcl-ComboBox-FindColor c 3)
                     (dcl-ComboBox-FindColor c 156)
                     (dcl-ComboBox-AddColor c 156)
                     (dcl-ComboBox-FindColor c 156)
                     (dcl-ComboBox-GetLBText c 9)
                     (dcl-ComboBox-GetItemData c 9)
                     (dcl-ComboBox-GetCurSel c)
                     (dcl-ComboBox-AddColor c 257))")))
  (is (equal '(27 "0.05 mm" "2.11 mm" 0 1 nil "Closed filled" 0)
             (cad-combos-value
              "(setq c Demo/Main/Weight)
               (list (dcl-ComboBox-GetCount c)
                     (dcl-ComboBox-GetLBText c (dcl-ComboBox-FindLineWeight c 5))
                     (dcl-ComboBox-GetLBText c 26)
                     (dcl-ComboBox-FindLineWeight c -1)
                     (dcl-ComboBox-FindLineWeight c -2)
                     (dcl-ComboBox-FindLineWeight c 7)
                     (dcl-ComboBox-GetLBText Demo/Main/Arrow 0)
                     (dcl-ComboBox-GetCount Demo/Main/Plotter))"))))

(test layers-and-linetypes-are-those-of-the-drawing
  (let ((*drawing-p* t))
    (is (equal '(("0" "Aaa" "Zzz") 0 ("ByBlock" "ByLayer" "Continuous") -1
                 ("0" "Aaa" "Later" "Zzz") t)
               (cad-combos-value
                  "(defun layer (name)
                     (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\")
                                    '(100 . \"AcDbLayerTableRecord\") (cons 2 name)
                                    '(70 . 0))))
                   (layer \"Zzz\") (layer \"Aaa\")
                   (setq c Demo/Main/Layer)
                   ;; the drawing had none of them when the form was opened
                   (dcl-ComboBox-AddString c \"not a layer\")
                   (list (dcl-Control-GetList c)
                         (dcl-ComboBox-GetCurSel c)
                         (dcl-Control-GetList Demo/Main/Linetype)
                         (progn (layer \"Later\") (dcl-ComboBox-Clear c)
                                (dcl-ComboBox-GetCurSel c))
                         (dcl-Control-GetList c)
                         ;; this does not disturb who reads the table, in the order made
                         (progn (tblnext \"LAYER\" T)
                                (dcl-ComboBox-Clear c)
                                (= \"Zzz\" (cdr (assoc 2 (tblnext \"LAYER\"))))))")))))

(test layers-are-shown-with-their-colour-and-state
  (let ((*drawing-p* t))
    (let ((sent (nth-value 1 (cad-combos-value
                              "(defun layer (name colour flags more)
                                 (entmake (append (list '(0 . \"LAYER\")
                                                        '(100 . \"AcDbSymbolTableRecord\")
                                                        '(100 . \"AcDbLayerTableRecord\")
                                                        (cons 2 name) (cons 70 flags)
                                                        (cons 62 colour))
                                                  more)))
                               (layer \"b\" 1 1 nil) (layer \"c\" -3 0 nil)
                               (layer \"d\" 5 4 '((420 . 658140)))
                               (dcl-ComboBox-Clear Demo/Main/Layer)
                               (dcl-Control-GetItemData Demo/Main/Layer)"))))
      ;; 0, then thawed or not, on or not, and a true colour
      (is (equal '((7 nil nil) (1 nil t) (3 t nil) ((10 10 220) nil nil))
                 (first (last (loop for id from 2 to 8
                                    append (sent-to sent id "LayerStates")))))))))

(test a-combo-box-of-folders-goes-through-them
  (uiop:with-temporary-file (:pathname file)
    (let* ((top (string-right-trim
                 "/\\" (substitute #\/ #\\ (uiop:native-namestring
                                            (uiop:pathname-directory-pathname file)))))
           (base (format nil "clal-opendcl-~A" (pathname-name file)))
           (made (uiop:ensure-directory-pathname (format nil "~A/~A" top base))))
      (unwind-protect
           (progn
             (ensure-directories-exist (merge-pathnames "inside/" made))
             (destructuring-bind (none added dir text sub last)
                 (cad-combos-value
                  (format nil "(setq c Demo/Main/Folder)
                               (list (dcl-ComboBox-GetCurSel c)
                                     (dcl-ComboBox-AddPath c ~S)
                                     (dcl-ComboBox-GetDir c)
                                     (dcl-Control-GetText c)
                                     (dcl-ComboBox-GetLBText c
                                       (1+ (dcl-ComboBox-GetCurSel c)))
                                     (progn (dcl-ComboBox-AddPath c ~S)
                                            (= (1+ (dcl-ComboBox-GetCurSel c))
                                               (dcl-ComboBox-GetCount c))))"
                          (format nil "~A/~A/" top base)
                          (format nil "~A/~A/./inside" top base)))
               (is (eql -1 none))
               (is (eq t added))
               (flet ((same (name path)
                        (string= (substitute #\/ #\\ name)
                                 (format nil "~A/~A~A" top base path))))
                 (is (same dir "/"))
                 (is (same text ""))
                 (is (same sub "/inside")))
               (is (eq t last))))
        (uiop:delete-directory-tree made :validate (constantly t)
                                         :if-does-not-exist :ignore)))))

(test the-functions-of-cad-combo-boxes-refuse-others
  (call-with-opendcl
   '((:form-closed 1 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project)
                (defun c:Main#OnInitialize (/)
                  (setq e (vl-catch-all-apply 'dcl-ComboBox-FindColor
                                              (list Demo/Main/Weight 1))))
                (dcl-Form-Show Demo/Main)")
     (is (search "is not a combo box for colours"
                 (evaluate "(vl-catch-all-error-message e)"))))
   (cad-combos-project)))

(test the-qt-renderer-gives-its-fonts-and-follows-folders
  (call-with-user
   '((:select "Main" "Colour" 5) (:select "Main" "Folder" 0) (:key "Main" :enter))
   (lambda ()
     (evaluate "(setq trace nil)
                (defun c:Main#OnSelChanged (index text /)
                  (setq trace (cons (list index text) trace)))
                (defun c:Main#OnInitialize (/)
                  (setq fonts (dcl-Control-GetList Demo/Main/Font)))
                (dcl-Form-Show Demo/Main)")
     (is (listp (evaluate "fonts")))
     (is (every #'stringp (evaluate "fonts")))
     (is (equal '(5 "Cyan") (evaluate "(last trace)")))
     (is (eql 0 (evaluate "(caar trace)"))))
   (cad-combos-project '("Font" 8 ""))))

(test the-user-chooses-another-colour-in-a-combo-box
  (call-with-user
   ;; the item after the last one opens the dialog
   '((:select "Main" "Colour" 9) (:answer "Select Color" :escape)
     (:select "Main" "Colour" 9) (:answer "Select Color" "120" t)
     (:select "Main" "Colour" 10) (:answer "Select Color" 1) (:answer "Select Color" "OK")
     (:select "Main" "Colour" 10) (:answer "Select Color" "Color 120" t)
     (:key "Main" :enter))
   (lambda ()
     (evaluate "(setq trace nil)
                (defun c:Main#OnSelChanged (index text /)
                  (setq trace (cons (list index text) trace)
                        after (length (dcl-Control-GetList Demo/Main/Colour))
                        found (dcl-ComboBox-FindColor Demo/Main/Colour 120)))
                (defun c:Main#OnInitialize (/)
                  (setq before (length (dcl-Control-GetList Demo/Main/Colour))))
                (dcl-Form-Show Demo/Main)")
     (is (equal '((9 "Color 120") (2 "Red") (9 "Color 120")) (evaluate "(reverse trace)")))
     (is (equal '(9 10 9) (evaluate "(list before after found)"))))
   (cad-combos-project)))
