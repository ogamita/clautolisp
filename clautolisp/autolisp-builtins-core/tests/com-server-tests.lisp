(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The helper servers of com-servers.lisp. The answers are those of AutoCAD 2022 and BricsCAD
;;;; V27 on Windows (probes/sunset/results/activex-step3b-*.txt); the same programs run on every
;;;; system, but for the command lines.

(defparameter +refused+
  "(defun bad (f args) (vl-catch-all-error-p (vl-catch-all-apply f args))) "
  "Whether F refuses ARGS.")
(defparameter +dictionary+ "(setq d (vlax-create-object \"Scripting.Dictionary\")) ")
(defparameter +shell+ "(setq w (vlax-create-object \"WScript.Shell\")) ")

(defun %com-server-test-directory ()
  (let ((directory (uiop:ensure-directory-pathname
                    (merge-pathnames (format nil "clal-com-~36R" (random (expt 36 8)
                                                                         (make-random-state t)))
                                     (uiop:temporary-directory)))))
    (ensure-directories-exist directory)))

(defmacro %with-file-system-checks ((dialect) &body body)
  "As %WITH-ACTIVEX-CHECKS, with the server in F and a new folder's name in TD."
  `(%with-activex-checks (,dialect)
     (let* ((directory (%com-server-test-directory))
            (prelude (format nil "(setq f (vlax-create-object \"Scripting.FileSystemObject\") td \"~A\") (defun at (n) (strcat td \"/\" n)) (defun put (n s / o) (setq o (vlax-invoke f 'CreateTextFile (at n) -1 0)) (vlax-invoke o 'Write s) (vlax-invoke o 'Close) n) (defun text (n / o r) (setq o (vlax-invoke f 'OpenTextFile (at n) 1) r (vlax-invoke o 'ReadAll)) (vlax-invoke o 'Close) r) "
                             (string-right-trim "/" (substitute #\/ #\\ (uiop:native-namestring directory))))))
       (unwind-protect
            (flet ((is-put (expected source)
                     (is-print expected (concatenate 'string +refused+ prelude source))))
              ,@body)
         (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore)))))

(test the-helper-servers-are-created
  (%with-activex-checks (dialect)
    (is-print "(VLA-OBJECT VLA-OBJECT VLA-OBJECT nil nil)"
              "(mapcar '(lambda (n / o) (if (setq o (vlax-create-object n)) (type o))) '(\"WScript.Shell\" \"scripting.dictionary\" \"Scripting.FileSystemObject\" \"No.Such.Server\" \"\"))")
    (is-print "(nil 0 T)"
              "(setq o (vlax-create-object \"WScript.Shell\")) (list (vlax-object-released-p o) (vlax-release-object o) (vlax-object-released-p o))"))
  ;; measured: BricsCAD V26 on macOS has none of them
  (is (string-equal "(nil nil)"
                    (%activex-print :bricscad-v26-macos
                                    "(mapcar 'vlax-create-object '(\"WScript.Shell\" \"No.Such.Server\"))"))))

(test a-dictionary-keeps-its-entries-in-order
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +refused+ +dictionary+ source))))
      (is-put "(nil nil 2 (\"k\" \"b\") (1 \"two\") -1 0 T)"
              "(list (vlax-invoke d 'Add \"k\" 1) (vlax-invoke d 'Add \"b\" \"two\") (vlax-get d 'Count) (vlax-invoke d 'Keys) (vlax-invoke d 'Items) (vlax-invoke d 'Exists \"k\") (vlax-invoke d 'Exists \"z\") (bad 'vlax-invoke (list d 'Add \"k\" 5)))")
      (is-put '("(3 8 0 (7 \"two\" nil) (\"k\" \"c\" \"z\"))" "(2 8 0 (7 \"two\" nil) (\"k\" \"c\" \"z\"))")
              "(vlax-put-property d 'Item \"k\" 7) (vlax-put-property d 'Item \"b\" \"two\") (setq r (mapcar '(lambda (k) (vlax-variant-type (vlax-get-property d 'Item k))) '(\"k\" \"b\" \"z\"))) (vlax-put-property d 'Key \"b\" \"c\") (append r (list (vlax-invoke d 'Items) (vlax-invoke d 'Keys)))")
      (is-put "(8204 (\"a\" (1 2) nil) T nil 0 (nil nil))"
              "(vlax-invoke d 'Add 2.5 \"a\") (vlax-invoke d 'Add \"l\" '(1 2)) (vlax-invoke d 'Add nil nil) (setq r (list (vlax-variant-type (vlax-invoke-method d 'Items)) (vlax-invoke d 'Items) (bad 'vlax-invoke (list d 'Remove \"none\")))) (append r (list (vlax-invoke d 'RemoveAll) (vlax-get d 'Count) (list (vlax-invoke d 'Keys) (vlax-invoke d 'Items))))")
      (is-put "(-1 1 T)"
              "(vlax-put-property d 'CompareMode 1) (vlax-invoke d 'Add \"Ab\" 1) (list (vlax-invoke d 'Exists \"aB\") (vlax-get d 'CompareMode) (bad 'vlax-put-property (list d 'CompareMode 0)))")
      (is-put "(T T nil T nil T T T T)"
              "(list (vlax-method-applicable-p d 'Exists) (vlax-property-available-p d 'Count) (vlax-property-available-p d 'Count t) (vlax-property-available-p d 'Item t) (vlax-property-available-p d 'Nope) (bad 'vlax-get (list d 'Item)) (bad 'vlax-invoke (list d 'Item \"k\")) (bad 'vlax-invoke (list d 'Add \"x\")) (bad 'vlax-get (list d 'Nope)))")
      (is-put '("T" "nil") "(vlax-invoke d 'Add \"k\" 1) (bad 'vlax-map-collection (list d 'print))"))))

(test the-shell-knows-the-environment
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected (concatenate 'string +refused+ +shell+ source))))
      (is-put "(\"abc\" \"abc\" \"<abc>%CLALNONE%\" nil \"\" T)"
              "(setq e (vlax-get-property w 'Environment \"Process\")) (vlax-put-property e 'Item \"CLALVAR\" \"abc\") (list (vlax-get-property e 'Item \"CLALVAR\") (getenv \"CLALVAR\") (vlax-invoke w 'ExpandEnvironmentStrings \"<%CLALVAR%>%CLALNONE%\") (vlax-invoke e 'Remove \"CLALVAR\") (vlax-get-property e 'Item \"CLALVAR\") (< 0 (vlax-get e 'Length)))")
      ;; the variables are counted whatever is in them: Windows gives them in its code page
      (is-put "(T T)"
              (format nil "(setq e (vlax-get-property w 'Environment \"Process\")) (vlax-put-property e 'Item \"CLALVAR\" \"a~Cb~C\") (setq n (vlax-get e 'Length) l (strlen (getenv \"CLALVAR\"))) (vlax-invoke e 'Remove \"CLALVAR\") (list (< 0 n) (= 4 l))"
                      (code-char 215) (code-char 8230)))
      (is-put "(T T T T T)"
              "(list (= 'STR (type (vlax-get w 'CurrentDirectory))) (bad 'vlax-put-property (list w 'CurrentDirectory \"/no/such/dir9\")) (bad 'vlax-invoke (list w 'Environment \"Process\")) (bad 'vlax-invoke (list w 'RegRead \"HKCU\\\\Software\\\\NoSuchKey9\\\\x\")) (bad 'vlax-invoke (list w 'SendKeys \"a\")))"))))

(test the-shell-runs-programs
  (%with-activex-checks (dialect)
    (flet ((is-put (expected source)
             (is-print expected
                       (format nil "~A~A(setq c1 ~S c2 ~S) ~A" +refused+ +shell+
                               (if (uiop:os-windows-p) "cmd /c exit 3" "sh -c 'exit 3'")
                               (if (uiop:os-windows-p)
                                   "cmd /c echo hello&exit 4"
                                   "sh -c 'echo hello; exit 4'")
                               source))))
      (is-put "(3 3 0 T)"
              "(list (vlax-invoke w 'Run c1 0 -1) (vlax-invoke-method w 'Run c1 0 :vlax-true) (vlax-invoke w 'Run c1 0) (bad 'vlax-invoke (list w 'Run \"nosuchprogram9\" 0 -1)))")
      (is-put "(\"hello\" 1 4 -1)"
              "(setq x (vlax-invoke w 'Exec c2) o (vlax-get x 'StdOut) r (vlax-invoke o 'ReadLine)) (vlax-invoke o 'ReadAll) (list r (vlax-get x 'Status) (vlax-get x 'ExitCode) (vlax-get o 'AtEndOfStream))"))))

(test paths-are-taken-apart
  (%with-activex-checks (dialect)
    (is-print "((\"b.tar.gz\" \"b.tar\" \"gz\" \"C:\\\\a\" \"C:\") (\"a\" \"a\" \"\" \"C:\\\\\" \"C:\") (\"b\" \"b\" \"\" \"\" \"\") (\"\" \"\" \"\" \"\" \"\") (\"\" \"\" \"\" \"\" \"C:\") (\"e.txt\" \"e\" \"txt\" \"c/d\" \"\") (\"x\" \"x\" \"\" \"\\\\\\\\srv\\\\sh\" \"\\\\\\\\srv\\\\sh\"))"
              "(setq f (vlax-create-object \"Scripting.FileSystemObject\")) (mapcar '(lambda (s) (mapcar '(lambda (m) (vlax-invoke f m s)) '(GetFileName GetBaseName GetExtensionName GetParentFolderName GetDriveName))) '(\"C:\\\\a\\\\b.tar.gz\" \"C:\\\\a\\\\\" \"b\" \"\" \"C:\\\\\" \"c/d/e.txt\" \"\\\\\\\\srv\\\\sh\\\\x\"))")
    (is-print "(\"C:\\\\a\\\\b\" \"C:\\\\a\\\\b\" \"C:\\\\a\\\\c\" 12)"
              "(setq f (vlax-create-object \"Scripting.FileSystemObject\")) (list (vlax-invoke f 'BuildPath \"C:\\\\a\" \"b\") (vlax-invoke f 'BuildPath \"C:\\\\a\\\\\" \"b\") (vlax-invoke f 'GetAbsolutePathName \"C:\\\\a\\\\b\\\\..\\\\.\\\\c\") (strlen (vlax-invoke f 'GetTempName)))")))

(test text-files-are-written-and-read
  (%with-file-system-checks (dialect)
    (is-put "((1 1) (1 4) (2 1) (\"one two\" \"\" \"three\") -1 T T)"
            "(setq o (vlax-invoke f 'CreateTextFile (at \"a.txt\") -1 0)) (defun lc () (list (vlax-get o 'Line) (vlax-get o 'Column))) (setq r (list (lc))) (vlax-invoke o 'Write \"one\") (setq r (cons (lc) r)) (vlax-invoke o 'WriteLine \" two\") (setq r (cons (lc) r)) (vlax-invoke o 'WriteBlankLines 1) (vlax-invoke o 'Write \"three\") (vlax-invoke o 'Close) (setq r (reverse r) o (vlax-invoke f 'OpenTextFile (at \"a.txt\") 1) l nil) (while (= 0 (vlax-get o 'AtEndOfStream)) (setq l (cons (vlax-invoke o 'ReadLine) l))) (setq r (append r (list (reverse l) (vlax-get o 'AtEndOfStream) (bad 'vlax-invoke (list o 'ReadLine)) (bad 'vlax-invoke (list o 'Write \"x\"))))) (vlax-invoke o 'Close) r")
    (is-put "(\"on\" 3 \"two\" \"abcd\" \"ab\" 6 T T)"
            "(put \"a.txt\" \"one two\") (setq o (vlax-invoke f 'OpenTextFile (at \"a.txt\") 1) r (list (vlax-get o 'Column) (vlax-invoke o 'Read 2))) (setq r (list (cadr r) (vlax-get o 'Column))) (vlax-invoke o 'Skip 2) (setq r (append r (list (vlax-invoke o 'ReadAll)))) (vlax-invoke o 'Close) (put \"b.txt\" \"ab\") (setq o (vlax-invoke f 'OpenTextFile (at \"b.txt\") 8)) (vlax-invoke o 'Write \"cd\") (vlax-invoke o 'Close) (setq o (vlax-invoke f 'CreateTextFile (at \"u.txt\") -1 -1)) (vlax-invoke o 'Write \"ab\") (vlax-invoke o 'Close) (setq o (vlax-invoke f 'OpenTextFile (at \"u.txt\") 1 0 -1) u (vlax-invoke o 'ReadAll)) (vlax-invoke o 'Close) (append r (list (text \"b.txt\") u (vl-file-size (at \"u.txt\")) (bad 'vlax-invoke (list f 'CreateTextFile (at \"a.txt\") 0 0)) (bad 'vlax-invoke (list f 'OpenTextFile (at \"none.txt\") 1))))")))

(test files-are-copied-moved-and-deleted
  (%with-file-system-checks (dialect)
    ;; a new name without a type stays so
    (is-put "((\"new\" -1 0) T -1)"
            "(put \"a.txt\" \"x\") (setq g (vlax-invoke f 'GetFile (at \"a.txt\"))) (vlax-put g 'Name \"new\") (setq r (list (vlax-get g 'Name) (vlax-invoke f 'FileExists (at \"new\")) (vlax-invoke f 'FileExists (at \"new.txt\")))) (put \"b.txt\" \"x\") (list r (vl-file-rename (at \"b.txt\") (at \"b\")) (vlax-invoke f 'FileExists (at \"b\")))")
    (is-put '("(\"new.txt\" \"txt\" 5 T T \"hello\" T -1 0 T)" "(\"new.txt\" \"txt\" 5 T nil \"hello\" T -1 0 T)")
            "(put \"a.txt\" \"hello\") (setq g (vlax-invoke f 'GetFile (at \"a.txt\"))) (vlax-put g 'Name \"new.txt\") (list (vlax-get g 'Name) (vlax-invoke f 'GetExtensionName (vlax-get g 'Path)) (vlax-get g 'Size) (< 46000 (vlax-get g 'DateLastModified)) (bad 'vlax-invoke (list g 'Copy (at \"c.txt\"))) (progn (vlax-invoke f 'CopyFile (at \"new.txt\") (at \"d.txt\") 0) (text \"d.txt\")) (bad 'vlax-invoke (list f 'CopyFile (at \"new.txt\") (at \"d.txt\") 0)) (progn (vlax-invoke f 'MoveFile (at \"d.txt\") (at \"e.txt\")) (vlax-invoke f 'FileExists (at \"e.txt\"))) (progn (vlax-invoke f 'DeleteFile (at \"*.txt\")) (vlax-invoke f 'FileExists (at \"e.txt\"))) (bad 'vlax-invoke (list f 'DeleteFile (at \"none.txt\"))))")
    (is-put "((\"s\" 0 2 (\"a.txt\" \"b.txt\") 1 \"t\" T) (-1 \"x\") (0 -1) 0 T)"
            "(vlax-invoke f 'CreateFolder (at \"s\")) (put \"s/b.txt\" \"x\") (put \"s/a.txt\" \"yy\") (setq h (vlax-invoke f 'GetFolder (at \"s\"))) (vlax-invoke (vlax-get h 'SubFolders) 'Add \"t\") (vlax-for x (vlax-get h 'Files) (setq l (cons (vlax-get x 'Name) l))) (setq r (list (vlax-get h 'Name) (vlax-get h 'IsRootFolder) (vlax-get (vlax-get h 'Files) 'Count) (reverse l) (vlax-get (vlax-get h 'SubFolders) 'Count) (vlax-get (vlax-get-property (vlax-get h 'SubFolders) 'Item \"t\") 'Name) (bad 'vlax-invoke (list f 'CreateFolder (at \"s\"))))) (vlax-invoke f 'CopyFolder (at \"s\") (at \"c\")) (setq r (list r (list (vlax-invoke f 'FolderExists (at \"c/t\")) (text \"c/b.txt\")))) (vlax-invoke f 'MoveFolder (at \"c\") (at \"m\")) (setq r (append r (list (mapcar '(lambda (n) (vlax-invoke f 'FolderExists (at n))) '(\"c\" \"m\"))))) (vlax-invoke f 'DeleteFolder (at \"m\")) (append r (list (vlax-invoke f 'FolderExists (at \"m\")) (bad 'vlax-invoke (list f 'GetFolder (at \"m\")))))")))
