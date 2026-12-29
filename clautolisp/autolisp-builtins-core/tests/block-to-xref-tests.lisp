;;;; block-to-xref-tests.lisp -- -BLOCKTOXREF, and the base point of a block that -WBLOCK writes
;;;; (probe-block-to-xref.lsp, -2 to -6, BricsCAD V25, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +blocks-and-files+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"FILEDIA\" 0) (setvar \"CLAYER\" \"0\")
(defun block (n x) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 1.0 1.0 0.0))) (entmake (list '(0 . \"LINE\") '(10 0.0 0.0 0.0) (list 11 x 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))))
(defun in (n x) (entmake (list '(0 . \"INSERT\") (cons 2 n) (list 10 x 0.0 0.0) '(41 . 2.0) '(50 . 0.5))) (entlast))
(defun drop (f) (if (findfile f) (vl-file-delete f)) f)
(defun file (n) (strcat dir n \".dxf\"))
(defun go (l) (apply 'command (cons \"_.-BLOCKTOXREF\" l)) (setq a (logand 3 (getvar \"CMDACTIVE\"))) (repeat 3 (if (/= 0 (getvar \"CMDACTIVE\")) (command))) a)
(defun name (e) (cdr (assoc 2 (entget e))))
(defun known (n / b) (if (setq b (tblsearch \"BLOCK\" n)) (list (cdr (assoc 70 b)) (cdr (assoc 10 b)) (if (assoc 1 b) (vl-filename-base (cdr (assoc 1 b)))))))
(block \"BA\" 4.0) (block \"BB\" 7.0) (setq i1 (in \"BA\" 10.0) i2 (in \"BA\" 20.0) i3 (in \"BB\" 30.0))
(command \"_.-WBLOCK\" (drop (file \"xf\")) \"BB\")
"
  "FILE is a file in the folder DIR, xf is that of BB. GO runs the command and gives CMDACTIVE. KNOWN: the flags of a block, its base
point and its file.")

(defun %block-files-give (cases &optional (dialect :bricscad-v25))
  (loop for (source value) in cases
        do (uiop:with-temporary-file (:pathname place)
             ;; a folder of its own, so that the names of the files can be the same each time
             (let ((folder (uiop:ensure-directory-pathname (concatenate 'string (uiop:native-namestring place) "-d"))))
               (ensure-directories-exist folder)
               (unwind-protect
                    (let ((result (%dialect-print dialect (format nil "(progn (setq dir ~S) ~A ~A)" (%lisp-path folder) +blocks-and-files+ source))))
                      (is (string-equal value result) "~A: ~A, not ~A" source result value))
                 (uiop:delete-directory-tree folder :validate (constantly t) :if-does-not-exist :ignore))))))

(test a-reference-takes-the-place-of-a-block
  (%block-files-give
   '(;; by name, all of them; the block goes, or not
     ("(list (go (list \"nope\" \"BA\" (file \"xf\") \"\")) (mapcar 'name (list i1 i2 i3)) (known \"BA\") (known \"xf\") (cdr (assoc 41 (entget i1))))"
      "(0 (\"xf\" \"xf\" \"BB\") nil (36 (1.0 1.0 0.0) \"xf\") 2.0)")
     ("(list (go (list \"BA\" (file \"xf\") \"_N\")) (mapcar 'name (list i1 i2 i3)) (known \"BA\"))" "(0 (\"xf\" \"xf\" \"BB\") (0 (1.0 1.0 0.0) nil))")
     ("(list (go (list \"=\" i1 (file \"xf\") \"\")) (mapcar 'name (list i1 i2 i3)))" "(0 (\"xf\" \"xf\" \"BB\"))")
     ;; those that are selected: BB has no other insert
     ("(list (go (list \"*\" \"_S\" i1 i3 \"\" (file \"xf\") \"\")) (mapcar 'name (list i1 i2 i3)) (known \"BA\") (known \"BB\"))"
      "(0 (\"xf\" \"BA\" \"xf\") (0 (1.0 1.0 0.0) nil) nil)")
     ;; a file that is not there, or without its extension, ends the command
     ("(list (go (list \"BA\" (file \"no\"))) (go (list \"BA\" (strcat dir \"xf\"))) (go '(\"\")) (mapcar 'name (list i1 i2 i3)))" "(0 0 0 (\"BA\" \"BA\" \"BB\"))")
     ;; a block has the name of the file already
     ("(list (progn (vl-file-copy (file \"xf\") (file \"BA\")) (go (list \"BA\" (file \"BA\") \"\"))) (mapcar 'name (list i1 i2 i3)) (known \"BA\") (known \"BA-1\"))"
      "(0 (\"BA-1\" \"BA-1\" \"BB\") nil (36 (1.0 1.0 0.0) \"BA\"))"))))

(test a-block-becomes-the-file-of-a-reference
  (%block-files-give
   '(("(list (go (list \"*\" \"_C\" \"_Y\" \"_Y\" \"_N\" \"BA\" \"\" (file \"new\"))) (mapcar 'name (list i1 i2 i3)) (known \"BA\") (not (findfile (file \"new\"))) (known \"*U0\"))"
      "(0 (\"BA\" \"BA\" \"BB\") (36 (1.0 1.0 0.0) \"new\") nil nil)")
     ;; without purging, the block stays under another name
     ("(list (go (list \"*\" \"_C\" \"_Y\" \"_Y\" \"_S\" i1 i3 \"\" \"_N\" (file \"n1\") (file \"n2\"))) (mapcar 'name (list i1 i2 i3)) (mapcar 'known '(\"BA\" \"BB\" \"*U0\" \"*U1\")))"
      "(0 (\"BA\" \"BA\" \"BB\") ((36 (1.0 1.0 0.0) \"n1\") (36 (1.0 1.0 0.0) \"n2\") (1 (1.0 1.0 0.0) nil) (1 (1.0 1.0 0.0) nil)))")
     ;; a file that is there is written over only after Yes; there is no such folder
     ("(list (go (list \"*\" \"_C\" \"_Y\" \"_Y\" \"_N\" \"BA\" \"\" (file \"xf\") \"\")) (car (known \"BA\")) (go (list \"*\" \"_C\" \"_Y\" \"_Y\" \"_N\" \"BA\" \"\" (file \"xf\") \"_Y\")) (car (known \"BA\")))"
      "(0 0 0 36)")
     ("(list (go (list \"*\" \"_C\" \"_Y\" \"_Y\" \"_N\" \"BA\" \"\" (strcat dir \"none/x.dxf\"))) (car (known \"BA\")))" "(0 0)")
     ;; nothing is written as long as answers are missing
     ("(progn (command \"_.-BLOCKTOXREF\" \"*\" \"_C\" \"_Y\" \"_Y\" \"_N\" \"BA\" \"\") (setq f (list (logand 3 (getvar \"CMDACTIVE\")))) (command (file \"new\")) (append f (list (getvar \"CMDACTIVE\") (known \"BA\") (known \"BA-1\"))))"
      "(1 0 (36 (1.0 1.0 0.0) \"new\") nil)"))))

(test the-file-of-a-block-has-its-base-point
  ;; -WBLOCK moves nothing: the point is INSBASE there
  (dolist (dialect '(:autocad-2022 :bricscad-v25))
    (%block-files-give '(("(progn (command \"_.-XREF\" \"_A\" (file \"xf\") '(0.0 0.0) 1 1 0) (list (caddr (list 0 0 (cadr (known \"xf\")))) (cdr (assoc 10 (entget (cdr (assoc -2 (tblsearch \"BLOCK\" \"xf\"))))))))"
                          "((1.0 1.0 0.0) (0.0 0.0 0.0))"))
                       dialect)))
