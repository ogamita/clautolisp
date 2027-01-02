;;;; GETFILED, ACAD_COLORDLG and ACAD_TRUECOLORDLG: the answers of AutoCAD 2022 and BricsCAD V25, 2027-01-02:
;;;; probe-file-dialogs.lsp and probe-color-dialogs.lsp. Here what is chosen in the dialog is typed.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defun %answers-of-dialogs (dialect cases)
  "For each (PROGRAM ANSWER...) of CASES what PROGRAM gives, ERR for an error."
  (loop for (program . answers) in cases
        collect (%picked-by-hand dialect
                                 (format nil "(setvar \"DIMZIN\" 0) (setq r (vl-catch-all-apply 'eval (list '~A))) (if (vl-catch-all-error-p r) 'err r)" program)
                                 (format nil "~{~A~%~}" answers))))

(defun %same-answers-p (expected got) (and (= (length expected) (length got)) (every #'string-equal expected got)))

(test files-asked-for-by-getfiled
  (uiop:with-temporary-file (:pathname path :type "lsp")
    (let* ((file (%lisp-path path)) (cut (1+ (position #\/ file :from-end t))) (folder (subseq file 0 cut)) (name (subseq file cut))
           (bare (subseq name 0 (- (length name) 4))) (new (concatenate 'string bare "-new")))
      (flet ((ask (default types flags) (format nil "(getfiled \"Files\" ~S ~S ~A)" default types flags))
             (printed (text) (format nil "~S" text)))
        (dolist (dialect '(:autocad-2022 :bricscad-v25))
          (let ((got (%answers-of-dialogs
                      dialect
                      (list (list (ask "" "lsp" 0) ".") (list (ask "" "lsp" 0) "") (list (ask "" "lsp" 0) file) (list (ask file "lsp" 0) "")
                            ;; the type is added
                            (list (ask "" "lsp" 0) (concatenate 'string folder bare)) (list (ask folder "txt;lsp" 0) bare)
                            (list (ask folder "lsp" 1) new)
                            ;; one that is there, without and with the question
                            (list (ask folder "lsp" 33) name) (list (ask folder "lsp" 1) name "Yes") (list (ask folder "lsp" 1) name "" new)
                            ;; one that is not there is asked for again
                            (list (ask folder "lsp" 0) new name)
                            (list (ask file "lsp" 8) "")
                            (list "(getfiled nil \"\" \"lsp\" 0)") (list "(getfiled \"Files\" \"\" \"lsp\")") (list "(getfiled \"Files\" \"\" \"lsp\" \"0\")")
                            (list "(getfiled \"Files\" \"\" \"lsp\" 0.0)" "."))))
                (made (printed (concatenate 'string folder new ".lsp"))) (there (printed file)))
            (is (%same-answers-p (list "nil" "nil" there there there there made there there made there
                                       (if (eq dialect :bricscad-v25) (printed name) there)
                                       "ERR" "ERR" "ERR" (if (eq dialect :bricscad-v25) "nil" "ERR"))
                                 got)
                "~A: ~S" dialect got)))))))

(test colors-asked-for
  (let ((cases '(("(acad_colordlg 3)" "") ("(acad_colordlg 3)" ".") ("(acad_colordlg 256)" "") ("(acad_colordlg 0)" "") ("(acad_colordlg 5 nil)" "")
                 ("(acad_colordlg 5 T)" "") ("(acad_colordlg 3)" "300" "7") ("(acad_colordlg 3)" "ByLayer") ("(acad_colordlg 3 nil)" "ByLayer" "8")
                 ("(acad_truecolordlg 3)" ".") ("(acad_truecolordlg '(62 . 4))" "") ("(acad_truecolordlg 256)" "")
                 ("(cdr (assoc 420 (acad_truecolordlg '(420 . 2686760))))" "") ("(acad_truecolordlg 3)" "9")
                 ("(cdr (assoc 420 (acad_truecolordlg 3)))" "40,255,40")))
        (answers '("3" "nil" "256" "0" "5" "5" "7" "256" "8" "nil" "((62 . 4))" "((62 . 256))" "2686760" "((62 . 9))" "2686760")))
    (dolist (dialect '(:autocad-2022 :bricscad-v25))
      (let ((got (%answers-of-dialogs dialect cases))) (is (%same-answers-p answers got) "~A: ~S" dialect got))))
  ;; what is no color: an error on BricsCAD, no value on AutoCAD
  (dolist (program '("(acad_colordlg 300)" "(acad_colordlg -3)" "(acad_colordlg \"3\")" "(acad_colordlg nil)"))
    (is (string-equal "ERR" (first (%answers-of-dialogs :bricscad-v25 (list (list program))))) "~A" program)
    (is (string= "" (first (%answers-of-dialogs :autocad-2022 (list (list program))))) "~A" program)))

(test without-an-input-the-dialogs-are-cancelled
  (dolist (program '("(getfiled \"Files\" \"\" \"lsp\" 0)" "(acad_colordlg 3)" "(acad_truecolordlg 3)"))
    (is (string-equal "nil" (%dialect-print :lax program)))))
