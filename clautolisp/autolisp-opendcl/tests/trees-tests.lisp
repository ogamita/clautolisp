;;;; trees-tests.lisp -- trees: what their functions do, what the renderer is
;;;; told, and the same with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun trees-project ()
  "Main has a tree with images, all its events and labels that can be edited, Tree,
and one with nothing, Bare."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 600)
                              (integer-property "Height" 400)
                              (event "Initialize" "c:Main#OnInitialize")))
           (control 16 2
                    (list* (name-property "Tree")
                           (flag-property "EditLabels" t)
                           (flag-property "HasButtons" t)
                           (flag-property "HasLines" t)
                           (flag-property "LinesAtRoot" t)
                           (append
                            (loop for name in '("SelChanged" "ItemExpanding"
                                                "ItemExpanded" "DeleteItem"
                                                "BeginLabelEdit" "EndLabelEdit")
                                  collect (event name (format nil "c:~A" name)))
                            (placed 0 0 300 200)))
                    :images (images 3 16 15 :mask t))
           (control 16 3 (list* (name-property "Bare") (placed 300 0 300 200))))))
   '()))

(defparameter *tree-handlers*
  "(setq a Demo/Main/Tree b Demo/Main/Bare trace nil)
   (defun note (x) (setq trace (append trace (list x))))
   (defun c:SelChanged (text key /) (note (list 'sel text key)))
   (defun c:ItemExpanding (text key /) (note (list 'expanding text key)))
   (defun c:ItemExpanded (text key /) (note (list 'expanded text key)))
   (defun c:DeleteItem (text key /) (note (list 'delete text key)))
   (defun c:BeginLabelEdit (key /) (note (list 'begin key)))
   (defun c:EndLabelEdit (text key /)
     (note (list 'end text (dcl-Tree-GetItemLabel a key))))
   (defun fill (/)
     (dcl-Tree-AddParent a '((\"One\" \"1\") (\"Two\" \"2\" 0 1 2) (\"Three\" \"3\")))
     (dcl-Tree-AddChild a '((\"1\" \"b\" \"1b\") (\"1\" \"a\" \"1a\")
                            (\"1a\" \"deep\" \"1a1\") (\"3\" \"last\" \"3a\"))))
   (defun shown (/) (setq trace (vl-prin1-to-string trace)))")

(defun value-with-trees (program &optional (messages '()))
  "What PROGRAM gives once a and b are the trees and (FILL) puts items in a."
  (value-in-form (concatenate 'string *tree-handlers* program)
                 messages (trees-project)))

(defmacro trees-give (value program)
  `(is (equal ',value (value-with-trees ,program))))

(test items-are-added-to-a-tree
  (trees-give (t t nil nil 0 t t t 4 "top" "z" ("top" "k") nil)
              "(setq h (dcl-Tree-AddParent b \"top\" \"k\"))
               (list (numberp h) (= h (dcl-Tree-GetItemHandle b \"K\"))
                     ;; the key is taken; there is no such parent; taken again
                     (dcl-Tree-AddParent b \"other\" \"K\")
                     (dcl-Tree-AddChild b \"no\" \"x\")
                     (dcl-Tree-AddChild b h \"x\" \"k\")
                     (numberp (dcl-Tree-AddChild b h \"x\"))
                     (numberp (dcl-Tree-AddSibling b \"k\" \"y\"))
                     (numberp (dcl-Tree-AddSibling b \"k\" T \"z\"))
                     (dcl-Tree-GetCount b)
                     (dcl-Tree-GetItemLabel b h)
                     (dcl-Tree-GetItemLabel b (dcl-Tree-GetRootItem b))
                     (list (dcl-Tree-GetItemLabel b \"k\") (dcl-Tree-GetItemKey b h))
                     (dcl-Tree-GetItemKey b (dcl-Tree-GetRootItem b)))")
  (trees-give (t t 7 (-1 -1 -1) (0 1 2) (4 4 -1) (4 4 4) (4 5 4) 6)
              "(setq r (dcl-Tree-AddParent a '((\"x\" \"X\" 4) (\"y\" \"Y\"))))
               (dcl-Tree-Clear a)
               (list r (fill) (dcl-Tree-GetCount a)
                     (dcl-Tree-GetItemImages a \"1\")
                     (dcl-Tree-GetItemImages a \"2\")
                     (progn (dcl-Tree-AddParent a \"x\" \"X\" 4)
                            (dcl-Tree-GetItemImages a \"X\"))
                     (progn (dcl-Tree-SetItemImages a \"X\" 4)
                            (dcl-Tree-GetItemImages a \"X\"))
                     (progn (dcl-Tree-SetItemImages a \"X\" 4 5)
                            (dcl-Tree-GetItemImages a \"X\"))
                     (progn (dcl-Tree-SetExpandedImage a \"X\" 6)
                            (dcl-Tree-GetExpandedImage a \"X\")))"))

(test one-goes-from-item-to-item-in-a-tree
  (trees-give ("1" nil "1b" "1a" "1a" nil "2" nil "1" "1" "2" nil
                   "1b" "1" "1a" t nil t nil t)
              "(fill)
               (append
                (mapcar '(lambda (f k) (apply f (list a k)))
                        (list dcl-Tree-GetParentItem dcl-Tree-GetParentItem
                              dcl-Tree-GetFirstChildItem dcl-Tree-GetNextSiblingItem
                              dcl-Tree-GetParentItem dcl-Tree-GetNextSiblingItem)
                        (list \"1a\" \"1\" \"1\" \"1b\" \"1a1\" \"3\"))
                (list (dcl-Tree-GetPrevSiblingItem a \"3\")
                      (dcl-Tree-GetPrevSiblingItem a \"1\")
                      (dcl-Tree-GetPrevVisibleItem a \"2\")
                      (dcl-Tree-GetRootItem a)
                      (dcl-Tree-GetNextVisibleItem a \"1\")
                      (dcl-Tree-GetNextVisibleItem a \"3\"))
                (progn
                  (dcl-Tree-ExpandItem a \"1\" 1)
                  (list (dcl-Tree-GetNextVisibleItem a \"1\")
                        (dcl-Tree-GetPrevVisibleItem a \"1b\")
                        (dcl-Tree-GetPrevVisibleItem a \"2\")
                        (dcl-Tree-IsItemExpanded a \"1\")
                        (dcl-Tree-IsItemExpanded a \"3\")
                        (dcl-Tree-ItemHasChildren a \"3\")
                        (dcl-Tree-ItemHasChildren a \"2\")
                        (dcl-Tree-SortChildren a \"1\"))))"))

(test the-items-of-a-tree-open-and-are-selected
  (is (equal "((EXPANDING \"One\" \"1\") (EXPANDED \"One\" \"1\") AGAIN (EXPANDING \"a\" \"1a\") (EXPANDED \"a\" \"1a\") (SEL \"deep\" \"1a1\") (SEL \"One\" \"1\") T nil)"
             (value-with-trees
              "(fill)
               (dcl-Tree-ExpandItem a \"1\" 1)
               (dcl-Tree-ExpandItem a \"1\" -1)
               (dcl-Tree-ExpandItem a \"1\" 0)
               (note 'again)
               (dcl-Tree-SelectItem a \"1a1\")
               (dcl-Tree-ExpandItem a \"1\" -1)
               (dcl-Tree-SelectItem a \"1\")
               (note (dcl-Tree-SelectItem a \"\"))
               (note (dcl-Tree-GetSelectedItem a))
               (shown)"))))

(test items-are-removed-from-a-tree
  (is (equal "((SEL \"a\" \"1a\") (DELETE \"b\" \"1b\") (DELETE \"deep\" \"1a1\") (DELETE \"a\" \"1a\") (DELETE \"One\" \"1\") (SEL \"Two\" \"2\") T 3 nil nil)"
             (value-with-trees
              "(fill)
               (dcl-Tree-ExpandItem a \"1\" 1) (setq trace nil)
               (dcl-Tree-SelectItem a \"1a\")
               (note (dcl-Tree-DeleteItem a \"1\"))
               (note (dcl-Tree-GetCount a))
               (note (dcl-Tree-GetItemHandle a \"1a1\"))
               (note (dcl-Tree-DeleteItem a \"1\"))
               (shown)")))
  ;; what was selected goes with it; its parent is no longer open
  (is (equal "((DELETE \"last\" \"3a\") (SEL \"Three\" \"3\") nil (EXPANDING \"Three\" \"3\") (EXPANDED \"Three\" \"3\"))"
             (value-with-trees
              "(fill)
               (dcl-Tree-SelectItem a \"3a\") (setq trace nil)
               (dcl-Tree-DeleteItem a \"3a\")
               (note (dcl-Tree-ExpandItem a \"3\" 1))
               (dcl-Tree-AddChild a \"3\" \"new\" \"3b\")
               (dcl-Tree-SelectItem a \"3b\") 
               (setq trace (reverse (cdr (reverse trace))))
               (shown)")))
  (is (equal "((T \"x\") 0 nil)"
             (value-with-trees
              "(dcl-Tree-AddParent a \"x\" \"X\")
               (defun c:DeleteItem (text key /) (note (list (numberp key) text)))
               (dcl-Tree-Clear a)
               (note (dcl-Tree-GetCount a))
               (note (dcl-Tree-GetRootItem a))
               (shown)"))))

(test items-of-a-tree-have-labels-and-data
  (trees-give ("One" t "new" nil nil 0 t 77 t 100000 nil ("new" -1 -1 "1"))
              "(fill)
               (list (dcl-Tree-GetItemText a \"1\") (dcl-Tree-SetItemLabel a \"1\" \"new\")
                     (dcl-Tree-GetItemLabel a (dcl-Tree-GetItemHandle a \"1\"))
                     (dcl-Tree-GetItemLabel a \"no\") (dcl-Tree-SetItemLabel a \"no\" \"x\")
                     (dcl-Tree-GetItemData a \"1\") (dcl-Tree-SetItemData a \"1\" 77)
                     (dcl-Tree-GetItemData a \"1\") (dcl-Tree-SetItemData a \"1\" 1e5)
                     (dcl-Tree-GetItemData a \"1\") (dcl-Tree-GetItemData a 0)
                     (dcl-Tree-GetItem a \"1\"))"))

(test the-renderer-gets-what-was-done-to-a-tree
  (multiple-value-bind (value sent)
      (value-with-trees
       "(dcl-Tree-AddParent a \"gone\")
        (dcl-Tree-Clear a)
        (setq p (dcl-Tree-AddParent a \"p\" 1)
              c (dcl-Tree-AddChild a p \"c\")
              d (dcl-Tree-AddSibling a c T \"B\" \"key\" 0 -1 2))
        (dcl-Tree-SetItemLabel a c \"a\")
        (dcl-Tree-SortChildren a p)
        (dcl-Tree-EnsureVisible a c)
        (dcl-Tree-SelectItem a \"key\")
        (dcl-Tree-SelectSetFirstVisible a c)
        (dcl-Tree-DeleteItem a c)
        (list p c d)")
    (destructuring-bind (p c d) value
      (is (equal `(((:clear)
                    (:add ,p 0 0 "p" 1 1 -1) (:add ,c ,p 0 "c" -1 -1 -1)
                    (:add ,d ,p ,c "B" 0 -1 2)
                    (:label ,c "a") (:order ,p (,c ,d))
                    (:open ,p t) (:show ,c) (:select ,d) (:top ,c) (:remove ,c)))
                 (sent-to sent 2 "Changes"))))))

(test the-user-changes-a-tree
  ;; the handles are known beforehand: the counter begins at 0
  (let ((clautolisp.autolisp-opendcl::*tree-item-count* 0))
    (call-with-opendcl
     '((:request 1 :event 1 2 "ItemExpanding" (1))
       (:property-changed 1 2 "ItemOpen" (1 t))
       (:event 1 2 "ItemExpanded" (1))
       (:property-changed 1 2 "SelectedItem" 2) (:event 1 2 "SelChanged" (2))
       (:event 1 2 "BeginLabelEdit" (2))
       (:property-changed 1 2 "EditedLabel" (2 "typed"))
       (:event 1 2 "EndLabelEdit" ("typed" 2))
       (:event 1 2 "SelChanged" (2))
       (:property-changed 1 2 "EditedLabel" (1 "MINE"))
       (:event 1 2 "EndLabelEdit" ("MINE" 1))
       (:property-changed 1 3 "EditedLabel" (3 "bare"))
       ;; of an item that is gone
       (:event 1 2 "SelChanged" (99)) (:property-changed 1 2 "EditedLabel" (99 "no"))
       (:event 1 2 "Clicked" ())
       (:form-closed 1 2 (0 0)))
     (lambda ()
       (evaluate (concatenate
                  'string "(dcl-Project-Load project)" *tree-handlers*
                  "(defun c:Main#OnInitialize (/)
                     (setq a Demo/Main/Tree b Demo/Main/Bare)
                     (dcl-Tree-AddParent a \"One\" \"1\")
                     (dcl-Tree-AddChild a \"1\" \"x\")
                     (dcl-Tree-AddParent b \"plain\"))
                   (defun c:ItemExpanding (text key /)
                     (note (list 'expanding text (dcl-Tree-IsItemExpanded a key)))
                     (dcl-Tree-AddChild a key \"late\"))
                   (defun c:ItemExpanded (text key /)
                     (note (list 'expanded text (dcl-Tree-IsItemExpanded a key))))
                   (defun c:EndLabelEdit (text key /)
                     (note (list 'end text (dcl-Tree-GetItemLabel a key)))
                     (if (= text \"MINE\") (dcl-Tree-SetItemLabel a key \"mine\"))
                     (setq labels (list (dcl-Tree-GetItemLabel a key)
                                        (dcl-Tree-GetSelectedItem a)
                                        (dcl-Tree-GetCount a))))
                   (dcl-Form-Show Demo/Main)"))
       (is (equal "((EXPANDING \"One\" nil) (EXPANDED \"One\" T) (SEL \"x\" 2) (BEGIN 2) (END \"typed\" \"x\") (SEL \"typed\" 2) (END \"MINE\" \"One\"))"
                  (evaluate "(vl-prin1-to-string trace)")))
       (is (equal '("mine" 2 3) (evaluate "labels")))
       (let ((messages (renderer-messages)))
         (is (equal '((:add 4 1 0 "late" -1 -1 -1))
                    (second (sent-to messages 2 "Changes"))))
         ;; before the answer: the renderer opens the item then
         (is (< (position "Changes" messages :from-end nil :start
                          (1+ (position :form-show messages :key #'first))
                          :test (lambda (name message)
                                  (and (eq (first message) :property-set)
                                       (string= name (fourth message)))))
                (position :reply messages :key #'first)))))
     (trees-project))))

(test wrong-arguments-of-trees
  (loop for (program part)
          in '(("ExpandItem a \"1\" 2" "-1, 0 or 1")
               ("AddParent a 3" "a string")
               ("AddParent a '(\"x\")" "a list of lists")
               ("AddParent a \"x\" \"k\" 1 2 3 4" "too many")
               ("GetItemKey a \"1\"" "a handle")
               ("GetItemLabel a" "too few")
               ("GetCount a 1" "too many"))
        for message = (value-with-trees
                       (format nil "(vl-catch-all-error-message
                                     (vl-catch-all-apply
                                      '(lambda () (dcl-Tree-~A))))"
                               program))
        do (is (and (stringp message) (search part message))
               "~A: ~S" program message)))

(test the-old-names-of-functions-work
  (is (null (loop for (alias . name)
                    in clautolisp.autolisp-opendcl::*opendcl-function-aliases*
                  unless (assoc name
                                clautolisp.autolisp-opendcl::*opendcl-functions*
                                :test #'string=)
                    collect alias))))

(test the-qt-renderer-shows-a-tree
  (call-with-user
   '((:item "Main" "Tree" "folder" :button) (:item "Main" "Tree" "file")
     (:item "Main" "Tree" "file") (:wait 600) (:type "Main" "Tree" "renamed")
     (:key "Main" :enter)
     (:item "Main" "Tree" "folder" :button)
     (:item "Main" "Bare" "x")
     (:key "Main" :enter))
   (lambda ()
     (let ((said
             (with-output-to-string (*standard-output*)
               (evaluate
                (concatenate
                 'string *tree-handlers*
                 "(defun c:Main#OnInitialize (/)
                    (setq a Demo/Main/Tree b Demo/Main/Bare)
                    (dcl-Tree-AddParent a \"folder\" \"f\")
                    (dcl-Tree-AddParent b '((\"w\") (\"x\")))
                    (dcl-Tree-AddChild a \"f\" \"later\" \"dummy\")
                    (note (list (dcl-Tree-GetFirstVisibleItem a)
                                (< 3 (dcl-Tree-GetVisibleCount a) 30)
                                (dcl-Tree-CancelLabelEdit a))))
                  (defun c:ItemExpanding (text key /)
                    (note (list 'expanding key))
                    (if (dcl-Tree-GetItemHandle a \"dummy\")
                      (progn (dcl-Tree-DeleteItem a \"dummy\")
                             (dcl-Tree-AddChild a key \"file\" \"g\"))))
                  (dcl-Form-Show Demo/Main)")))))
       (is (string= "" said)))
     ;; the tree that gets the focus selects its first item
     (is (equal "((\"f\" T nil) (SEL \"folder\" \"f\") (EXPANDING \"f\") (DELETE \"later\" \"dummy\") (EXPANDED \"folder\" \"f\") (SEL \"file\" \"g\") (BEGIN \"g\") (END \"renamed\" \"file\") (EXPANDING \"f\") (SEL \"folder\" \"f\") (EXPANDED \"folder\" \"f\"))"
                (evaluate "(vl-prin1-to-string trace)"))))
   (trees-project)))
