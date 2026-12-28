;;;; drawing-files-tests.lisp -- the list of the drawings in a folder and the
;;;; preview of a drawing: what their functions do, what the renderer is told, and
;;;; the same with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun drawing-files-project (&optional (style 0))
  "Main has a preview, View, a list of drawings with this SelectionStyle, List, and
a combo box of folders, Folder."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 25 2 "View" (placed 10 10 80 60))
           (list-control 30 3 "List"
                         (integer-property "SelectionStyle" style)
                         (event "SelChanged" "c:Main/List#OnSelChanged")
                         (event "FolderChanged" "c:Main/List#OnFolderChanged")
                         (event "DblClicked" "c:Main/List#OnDblClicked")
                         (placed 100 10 100 100))
           (list-control 9 4 "Folder"
                         (integer-property "ComboBoxStyle" 12)
                         (text-property "Text" "")
                         (placed 100 120 100 22)))))
   '()))

(defun call-in-folder-of-drawings (function)
  "Call FUNCTION with the name of a folder that has two folders, two drawings and
another file."
  (uiop:with-temporary-file (:pathname file)
    (let ((folder (uiop:ensure-directory-pathname
                   (format nil "~A-drawings" (uiop:native-namestring file)))))
      (unwind-protect
           (flet ((make (name)
                    (let ((file (merge-pathnames name folder)))
                      (ensure-directories-exist file)
                      (with-open-file (out file :direction :output)
                        (write-line "not really" out)))))
             (mapc #'make '("b.dwg" "A.DWG" "notes.txt" "sub/in.dwg"
                            "Empty/dwg.txt"))
             (funcall function
                      (string-right-trim
                       "/" (substitute #\/ #\\ (uiop:native-namestring
                                                (truename folder))))))
        (uiop:delete-directory-tree folder :validate (constantly t)
                                           :if-does-not-exist :ignore)))))

(defun with-slashes (value)
  "VALUE, the same on all systems."
  (cond ((stringp value) (substitute #\/ #\\ value))
        ((consp value) (cons (with-slashes (car value)) (with-slashes (cdr value))))
        (t value)))

(defun drawing-files-value (program folder &rest options)
  "The value of PROGRAM, where l is the list, p the preview and d is FOLDER."
  (destructuring-bind (&key (style 0) messages) options
    (multiple-value-bind (value sent)
        (value-in-form (format nil "(setq l Demo/Main/List p Demo/Main/View d ~S) ~A"
                               folder program)
                       messages (drawing-files-project style))
      (values (with-slashes value) sent))))

(test drawings-are-listed
  (call-in-folder-of-drawings
   (lambda (folder)
     (flet ((in (name) (concatenate 'string folder "/" name)))
       (multiple-value-bind (value sent)
           (drawing-files-value
            "(list (dcl-DwgList-Dir l d)
                   (dcl-DwgList-GetCount l)
                   (mapcar '(lambda (i) (dcl-DwgList-GetText l i)) '(0 1 2 3 4 -1))
                   (mapcar '(lambda (i) (dcl-DwgList-GetType l i)) '(0 1 2 3 4 -1))
                   (dcl-DwgList-GetDir l)
                   (dcl-DwgList-GetFileName l)
                   (dcl-DwgList-GetCurSel l)
                   (dcl-DwgList-SetCurSel l 2)
                   (dcl-DwgList-GetCurSel l)
                   (dcl-DwgList-GetFileName l)
                   (dcl-DwgList-GetSelectedItems l)
                   (dcl-DwgList-GetSelectedNths l)
                   (dcl-DwgList-GetSelCount l)
                   (dcl-DwgList-IsItemSelected l 2)
                   (dcl_DwgList_GetSel l 1)
                   (dcl-DwgList-SelectItem l 1)
                   (dcl-DwgList-DeleteItem l 0)
                   (dcl-DwgList-DeleteItem l 9)
                   (dcl-DwgList-GetCurSel l)
                   (dcl-DwgList-SetCurSel l -1)
                   (dcl-DwgList-GetCurSel l))"
            folder)
         (is (equal (list t 4 '("Empty" "sub" "A.DWG" "b.dwg" "" "")
                          '(0 0 1 1 nil nil) (in "") nil -1
                          t 2 (in "A.DWG") '("A.DWG") nil -1 t nil nil
                          t t 1 nil -1)
                    value))
         ;; the folder comes before what is in it
         (is (equal '("Folder" "List" "ItemData")
                    (remove-duplicates
                     (loop for (name nil control property) in sent
                           when (and (eq name :property-set) (eql control 3)
                                     (string/= property "Selection"))
                             collect property)
                     :test #'string= :from-end t)))
         (is (equal '("sub" "A.DWG" "b.dwg") (first (last (sent-to sent 3 "List")))))
         (is (equal '(0 1 1) (first (last (sent-to sent 3 "ItemData"))))))))))

(test several-drawings-can-be-selected
  (call-in-folder-of-drawings
   (lambda (folder)
     (is (equal (list t t nil 3 '(0 2 3) '("Empty" "A.DWG" "b.dwg") t '(2) 1 t
                      (concatenate 'string folder "/b.dwg"))
                (drawing-files-value
                 "(dcl-DwgList-Dir l d)
                  (list (dcl-DwgList-SelectItem l 0)
                        (dcl-DwgList-SelItemRange l 2 3 T)
                        (dcl-DwgList-SetCurSel l 1)
                        (dcl-DwgList-GetSelCount l)
                        (dcl-DwgList-GetSelectedNths l)
                        (dcl-DwgList-GetSelectedItems l)
                        (progn (dcl_DwgList_SetSel l 0 nil)
                               (dcl-DwgList-SelectItem l 3 nil))
                        (dcl-DwgList-GetSelectedNths l)
                        (dcl-DwgList-GetCurSel l)
                        (dcl-DwgList-SetAnchorIndex l 77)
                        (dcl-DwgList-GetFileName l))"
                 folder :style 1
                 :messages '((:reply 1 (:ok 1)) (:reply 2 (:ok nil))
                             (:reply 3 (:ok 3)))))))))

(test a-list-of-drawings-begins-in-the-current-folder
  (let ((value (drawing-files-value
                "(list (dcl-DwgList-GetDir l)
                       (progn (dcl-DwgList-Dir l \"/no/such/../folder/\")
                              (dcl-DwgList-GetDir l))
                       (dcl-DwgList-GetCount l))"
                "")))
    (is (char= #\/ (char (first value) (1- (length (first value))))))
    (is (string/= "/" (first value)))
    ;; with the drive, on Windows
    (is (uiop:string-suffix-p (second value) "/no/folder/"))
    (is (eql 0 (third value)))))

(test previews-are-loaded
  (call-in-folder-of-drawings
   (lambda (folder)
     (let ((file (concatenate 'string folder "/b.dwg")))
       (multiple-value-bind (value sent)
           (drawing-files-value
            "(list (dcl-DwgPreview-GetDwgName p)
                   (dcl-DwgPreview-LoadDwg p (strcat d \"/b.dwg\"))
                   (dcl-DwgPreview-SetHighlight p 1)
                   (dcl-DwgPreview-LoadDwg p \"no-such.dwg\")
                   (dcl-DwgPreview-LoadDwg p \"\")
                   (dcl-DwgPreview-GetDwgName p)
                   (dcl-DwgPreview-RemoveHighlight p)
                   (dcl-DwgPreview-Clear p)
                   (dcl-DwgPreview-GetDwgName p))"
            folder)
         (is (equal (list "" t t nil nil file t t "") value))
         (is (equal (list (list :property-set 1 2 "DwgName" file)
                          '(:draw 1 2 ((:highlight 1)))
                          '(:draw 1 2 ((:highlight)))
                          '(:property-set 1 2 "DwgName" ""))
                    (remove-if-not
                     (lambda (message)
                       (and (member (first message) '(:draw :property-set))
                            (eql 2 (third message))))
                     (with-slashes sent)))))))))

;;; With the real renderer

(test the-qt-renderer-opens-a-folder-of-drawings
  (call-in-folder-of-drawings
   (lambda (folder)
     (call-with-user
      ;; the lists are filled by the program: a busy computer needs the time
      '((:select "Main" "List" 1) (:double-click "Main" "List") (:wait 2000)
        (:select "Main" "List" 0) (:double-click "Main" "List") (:wait 2000)
        ;; the folder above
        (:select "Main" "Folder" 0) (:close "Main"))
      (lambda ()
        (is (string=
             ""
             (with-output-to-string (*standard-output*)
               (evaluate
                (format nil "(setq trace nil d ~S)
                  (defun note (x) (setq trace (append trace (list x))))
                  (defun c:Main#OnInitialize (/)
                    (dcl-DwgPreview-LoadDwg Demo/Main/View (strcat d \"/b.dwg\"))
                    (dcl-DwgPreview-SetHighlight Demo/Main/View 1)
                    (dcl-DwgList-Dir Demo/Main/List d))
                  (defun c:Main/List#OnSelChanged (index text /) (note text))
                  (defun c:Main/List#OnFolderChanged (path /)
                    (note path)
                    (note (dcl-DwgList-GetDir Demo/Main/List))
                    (note (dcl-Control-GetText Demo/Main/Folder)))
                  (defun c:Main/List#OnDblClicked (/)
                    (note (dcl-DwgList-GetFileName Demo/Main/List)))
                  (dcl-Form-Show Demo/Main)
                  (note (dcl-Control-GetText \"Demo\" \"Main\" \"Folder\"))"
                        folder)))))
        (let ((sub (concatenate 'string folder "/sub")))
          (is (equal (list "sub" sub (concatenate 'string sub "/") sub nil
                           "in.dwg" (concatenate 'string sub "/in.dwg"))
                     (butlast (with-slashes (evaluate "trace")))))
          (is (uiop:string-suffix-p (with-slashes (evaluate "(last trace)")) "/")
              "~S" (evaluate "(last trace)"))))
      (drawing-files-project)))))
