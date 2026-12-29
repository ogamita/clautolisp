(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; OPEN and its modes, reading and writing, VL-FILE-..., VL-MKDIR, VL-DIRECTORY-FILES, FINDFILE as on AutoCAD 2022 and
;;;; BricsCAD V25, 2026-12-30: probe-file-functions.lsp

(defun %files-give (cases)
  "Each of CASES is (EXPRESSION AUTOCAD [BRICSCAD]). (n NAME) is a name in a new folder, (put NAME CODES) writes a file,
(codes NAME) reads one, (try FUNCTION ARGUMENTS) gives E for an error."
  (loop for (dialect . column) in '((:autocad-2022 . 0) (:bricscad-v25 . 1))
        do (loop for (expression autocad bricscad) in cases
                 for expected = (if (= column 0) autocad (or bricscad autocad))
                 for folder = (uiop:ensure-directory-pathname
                               (merge-pathnames (format nil "ff-~36R-~36R" (random (expt 36 8)) (get-internal-real-time))
                                                (uiop:temporary-directory)))
                 do (ensure-directories-exist folder)
                    (unwind-protect
                         (let ((got (%dialect-print
                                     dialect
                                     (format nil "(progn (vl-load-com) (setq dir ~S)
(defun n (nn) (strcat dir nn))
(defun put (pn pl / pf) (setq pf (open (n pn) \"w\")) (foreach c pl (write-char c pf)) (close pf))
(defun codes (cn / cf cc cl) (if (setq cf (open (n cn) \"r\")) (progn (while (setq cc (read-char cf)) (setq cl (cons cc cl))) (close cf) (reverse cl)) 'none))
(defun try (tf ta / tr) (setq tr (vl-catch-all-apply tf ta)) (cond ((vl-catch-all-error-p tr) 'E) ((= 'FILE (type tr)) (close tr) 'F) (T tr)))
~A)"
                                             (substitute #\/ #\\ (namestring folder)) expression))))
                           (is (string-equal expected got) "~A ~A GIVES ~A" dialect expression got))
                      (uiop:delete-directory-tree folder :validate t :if-does-not-exist :ignore)))))

(test modes-of-open
  (%files-give
   '(("(mapcar '(lambda (m) (vl-file-delete (n \"a\")) (try 'open (list (n \"a\") m))) '(\"r\" \"w\" \"a\" \"R\" \"W\" \"A\" \"\" \"x\" \"rw\" \"r+\" \"w+\" \"rt\" \"wt\" \" r\" \"read\" \"write\" \"append\" nil 1))"
      "(nil F F nil F F nil E nil nil F nil F E nil F F E E)"
      "(nil F F nil F F E E nil nil F nil F E nil nil nil E E)")
     ("(list (try 'open (list \"\" \"r\")) (try 'open (list \"\" \"w\")) (try 'open (list dir \"r\")) (try 'open (list dir \"w\")) (try 'open (list (n \"no/x\") \"w\")) (try 'open (list (n \"f*\") \"w\")) (try 'open (list (n \"f?\") \"r\")))"
      "(nil nil nil nil nil nil nil)"))))

(test ends-of-text-files-at-lispsys-0
  (let ((read "(setvar \"LISPSYS\" 0) (put \"b\" '~A) (setq h (open (n \"b\") \"r\") l (list (read-line h) (read-line h) (read-line h) (read-line h))) (close h) (list l (codes \"b\"))"))
    (%files-give
     (loop for (codes . answers) in
           '(("(97 10 98)" "((\"a\" \"b\" nil nil) (97 10 98))")
             ("(97 13 98 10)" "((\"a\" \"b\" nil nil) (97 10 98 10))" "((\"a\\rb\" nil nil nil) (97 13 98 10))")
             ("(97 26 98 10 99)" "((\"a\" nil nil nil) (97))")
             ("(13 13 10 97)" "((\"\" \"\" \"\" \"a\") (10 10 10 97))" "((\"\\r\" \"a\" nil nil) (13 13 10 97))"))
           collect (cons (format nil read codes) answers)))
    (%files-give
     '(("(progn (setvar \"LISPSYS\" 0) (setq h (open (n \"b\") \"w\") l (mapcar '(lambda (c) (try 'write-char (list c h))) '(65 0 200 256 300 -1 nil))) (close h) (list l (codes \"b\")))"
        "((65 0 200 0 44 255 E) (65 200 0 44 255))"
        "((65 0 200 0 44 255 E) (65 0 200 0 44 255))")))))

(test files-that-are-open
  (%files-give
   '(("(progn (put \"b\" '(97 98)) (setq h (open (n \"b\") \"r\") l (list (vl-file-delete (n \"b\")) (vl-file-rename (n \"b\") (n \"c\")))) (close h) (list l (vl-file-rename (n \"b\") (n \"c\")) (vl-file-delete (n \"c\"))))"
      "((nil nil) T T)")
     ("(progn (setq h (open (n \"e\") \"w\")) (write-line \"abc\" h) (setq l (vl-file-size (n \"e\")) g (open (n \"e\") \"r\") r (read-line g)) (close g) (close h) (list l r (vl-file-size (n \"e\"))))"
      "(5 \"abc\" 5)" "(0 nil 5)"))))

(test files-and-folders-out-of-the-ordinary
  (%files-give
   '(("(list (vl-mkdir (n \"d1\")) (vl-mkdir (n \"d1\")) (vl-mkdir (n \"d2/\")) (vl-mkdir (n \"no/x\")) (vl-mkdir \"\") (vl-mkdir (n \"x*\")))"
      "(T nil T nil nil nil)")
     ("(progn (put \"b\" '(97 98 99)) (vl-mkdir (n \"d\")) (list (vl-file-copy (n \"b\") (n \"b\")) (vl-file-copy (n \"b\") (n \"d\")) (vl-file-copy (n \"b\") (n \"no/x\")) (vl-file-copy (n \"?\") (n \"w\")) (vl-file-copy (n \"b\") (n \"b\") T) (vl-file-size (n \"b\"))))"
      "(nil nil nil nil 3 6)" "(nil nil nil nil nil 3)")
     ("(progn (put \"b\" '(97)) (vl-mkdir (n \"d\")) (list (vl-file-rename (n \"b\") (n \"b\")) (vl-file-rename (n \"b\") (n \"no/x\")) (vl-file-rename (n \"d\") (n \"d3\")) (vl-file-directory-p (n \"d3\")) (vl-file-rename \"\" \"\")))"
      "(T nil T T nil)" "(T nil nil nil nil)")
     ("(progn (vl-mkdir (n \"d\")) (list (vl-file-size (n \"d\")) (vl-file-systime (n \"d\")) (vl-file-systime \"\") (vl-file-size (n \"*\")) (findfile (n \"*\")) (vl-file-directory-p \"\") (= (findfile (n \"d\")) (n \"d\")) (if (findfile (n \"d/\")) T)))"
      "(0 nil nil nil nil nil T nil)" "(0 nil nil nil nil nil T T)")
     ("(progn (put \"1.txt\" '(49)) (put \"3.lsp\" '(49)) (put \"4\" '(49)) (vl-mkdir (n \"sub\")) (mapcar '(lambda (a / r) (setq r (try 'vl-directory-files (cons (n \"\") a))) (if (listp r) (acad_strlsort r) r)) '((nil 2) (nil nil) (nil T) (\"*.\") (\"*.\" 1) (1))))"
      "((\"1.txt\" \"3.lsp\" \"4\") (\".\" \"..\" \"1.txt\" \"3.lsp\" \"4\" \"sub\") E (\".\" \"..\" \"4\" \"sub\") (\"4\") E)"
      "((\"1.txt\" \"3.lsp\" \"4\") E E (\".\" \"..\" \"4\" \"sub\") (\"4\") (\".\" \"..\" \"1.txt\" \"3.lsp\" \"4\" \"sub\"))"))))
