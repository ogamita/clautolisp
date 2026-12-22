;;;; file-dialogs-tests.lisp -- the forms that ask for a file.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun file-dialog-project (&key (style 1) several)
  "Main is a file dialog with a file explorer, Files."
  (project
   (list
    (form 5 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 500)
                              (integer-property "Height" 400)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 36 2 "Files"
                         (integer-property "Width" 500)
                         (integer-property "Height" 400)
                         (integer-property "FileExplorerStyle" style)
                         (flag-property "MultipleSelection" several)
                         (flag-property "OverWritePrompt" nil)
                         (text-property "Filter" "Drawings|*.dwg|All|*.*|")
                         (list (event "FolderChanged" "c:Main/Files#OnFolder"))))))
   '()))

(defun shown-dialog (arguments messages &rest options)
  "What dcl-Form-Show returns for Main and ARGUMENTS when the renderer says
MESSAGES, and what it was sent."
  (let ((value nil) (sent nil))
    (call-with-opendcl
     messages
     (lambda ()
       (evaluate "(dcl-Project-Load project)
                  (defun c:Main#OnInitialize (/) nil)")
       (setf value (evaluate (format nil "(dcl-Form-Show Demo/Main ~A)" arguments))
             sent (renderer-messages)))
     (apply #'file-dialog-project options))
    (values value sent)))

(defun chosen (&rest files)
  "What the renderer says when the user takes FILES."
  `((:property-changed 1 2 "Files" ,files) (:form-closed 1 1 (0 0))))

(test a-file-dialog-gives-the-file
  (is (equal "/a/b.dwg" (shown-dialog "" (chosen "/a/b.dwg"))))
  (is (eql 2 (shown-dialog "" '((:form-closed 1 2 (0 0))))))
  (is (eql 7 (shown-dialog "" '((:form-closed 1 7 (0 0)))))))

(test a-file-dialog-gives-several-files
  (is (equal '("/a/b.dwg" "/a/c.dwg")
             (shown-dialog "" (chosen "/a/b.dwg" "/a/c.dwg") :several t)))
  (is (equal '("/a/b.dwg") (shown-dialog "" (chosen "/a/b.dwg") :several t)))
  (is (eql 2 (shown-dialog "" '((:form-closed 1 2 (0 0))) :several t)))
  ;; only one can be saved
  (is (equal "/a/b.dwg"
             (shown-dialog "" (chosen "/a/b.dwg") :several t :style 0))))

(test a-file-dialog-starts-where-the-program-says
  (loop for (arguments start) in '(("" ("" ""))
                                   ("\"/a\"" ("/a/" ""))
                                   ("\"/a/\" \"b\"" ("/a/b" ""))
                                   ("\"c:\\\\a\\\\\" \"b\"" ("c:\\a\\b" ""))
                                   ("\"/a\" \"b\" \".dwg\"" ("/a/b" ".dwg"))
                                   ("\"\" \"b\" \"dwg\"" ("b" "dwg")))
        do (multiple-value-bind (value sent)
               (shown-dialog arguments (chosen "/x"))
             (is (equal "/x" value))
             (is (equal (list start) (sent-to sent 2 "Start")))
             ;; before it is shown
             (is (< (position "Start" sent :key #'fourth :test #'equal)
                    (position :form-show sent :key #'first))))))

(test a-file-dialog-forgets-the-files-of-the-last-time
  (call-with-opendcl
   (append (chosen "/a/b.dwg") '((:form-closed 2 1 (0 0))))
   (lambda ()
     (is (equal '("/a/b.dwg" "")
                (evaluate "(dcl-Project-Load project)
                           (defun c:Main#OnInitialize (/) nil)
                           (list (dcl-Form-Show Demo/Main)
                                 (dcl-Form-Show Demo/Main))"))))
   (file-dialog-project)))

(test a-file-explorer-is-asked
  (multiple-value-bind (value sent)
      (value-in-form
       "(setq f Demo/Main/Files)
        (list (dcl-FileExplorer-GetPathName f) (dcl-FileExplorer-GetFileName f)
              (dcl-FileExplorer-GetFileTitle f) (dcl-FileExplorer-GetFileExt f)
              (dcl-FileExplorer-GetFolderPath f)
              (dcl-FileExplorer-GetFolderName f)
              (dcl-FileExplorer-GetSelCount f)
              (dcl-FileExplorer-GetFileNameList f)
              (dcl-FileExplorer-SetOkButtonText f \"Take\"))"
       '((:reply 1 (:ok "/a/b.dwg")) (:reply 2 (:ok "b.dwg")) (:reply 3 (:ok "b"))
         (:reply 4 (:ok "dwg")) (:reply 5 (:ok "/a")) (:reply 6 (:ok "a"))
         (:reply 7 (:ok 1)) (:reply 8 (:ok ("b.dwg"))) (:reply 9 (:ok t)))
       (file-dialog-project))
    (is (equal '("/a/b.dwg" "b.dwg" "b" "dwg" "/a" "a" 1 ("b.dwg") t) value))
    (is (equal '("FileExplorer-SetOkButtonText" ("Take"))
               (loop for message in sent
                     when (and (eq (first message) :request)
                               (eql (second message) 9))
                       return (nthcdr 5 message))))))

(test the-qt-renderer-asks-for-files
  (uiop:with-temporary-file (:pathname file :stream out :type "dwg")
    (write-line "x" out)
    (close out)
    (let* ((file (truename file))
           (name (uiop:native-namestring file))
           (folder (uiop:native-namestring
                    (uiop:pathname-directory-pathname file))))
      (call-with-user
       `((:wait 200) (:choose "Main" "Files" ,(file-namestring file))
         (:wait 200) (:key "Main" :escape))
       (lambda ()
         (evaluate "(dcl-Project-Load project)
                    (defun c:Main#OnInitialize (/)
                      (setq where (dcl-FileExplorer-GetFolderPath Demo/Main/Files)))")
         (is (equal name (evaluate (format nil "(dcl-Form-Show Demo/Main ~S)" folder))))
         (is (equal (string-right-trim "/" folder) (evaluate "where")))
         (is (eql 2 (evaluate (format nil "(dcl-Form-Show Demo/Main ~S)" folder)))))
       (file-dialog-project)))))
