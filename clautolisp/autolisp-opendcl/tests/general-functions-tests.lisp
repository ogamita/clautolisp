;;;; general-functions-tests.lisp -- the functions that are for no form.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun asked (program &rest answers)
  "The value of PROGRAM when the renderer gives ANSWERS in turn; second value: what it
was asked, (FUNCTION ARGUMENTS) for each; third value: what was printed."
  (let ((value nil) (messages '()) (output ""))
    (call-with-opendcl
     (loop for answer in answers
           for number from 1
           collect `(:reply ,number (:ok ,answer)))
     (lambda ()
       (setf output (with-output-to-string (*standard-output*)
                      (setf value (evaluate program)))
             messages (loop for message in (renderer-messages)
                            when (eq (third message) :ask)
                              collect (cdddr message)))))
    (values value messages output)))

(defun without-renderer (program)
  "The value of PROGRAM when no window can be shown, and what was printed."
  (let ((value nil))
    (let ((output (with-output-to-string (*standard-output*)
                    (call-with-opendcl :none
                                       (lambda () (setf value (evaluate program)))))))
      (values value output))))

(defun fails-p (program &rest answers)
  (handler-case (progn (apply #'asked program answers) nil)
    (clautolisp.autolisp-runtime:autolisp-runtime-error () t)))

(test a-message-box-returns-the-button
  (loop for (arguments sent)
          in '(("\"Hello\"" ("OpenDCL" "Hello" (1) 0 0 nil))
               ("\"Hello\" \"Me\"" ("Me" "Hello" (1) 0 0 nil))
               ("\"Hello\" \"Me\" 2 4" ("Me" "Hello" (1) 0 4 nil))
               ("\"Hello\" 5" ("OpenDCL" "Hello" (6 7) 0 0 nil))
               ("\"Hello\" \"Me\" 15 3" ("Me" "Hello" (6 7) 1 3 nil))
               ("\"Hello\" \"Me\" 21 1 T" ("Me" "Hello" (3 4 5) 2 1 t))
               ("\"Hello\" \"Me\" 26 0 nil 1036" ("Me" "Hello" (6 7 2) 2 0 nil))
               ("\"Hello\" \"Me\" 14" ("Me" "Hello" (4 2) 1 0 nil))
               ("\"Hello\" \"Me\" 13" ("Me" "Hello" (1 2) 1 0 nil)))
        do (multiple-value-bind (value messages)
               (asked (format nil "(dcl-MessageBox ~A)" arguments) 7)
             (is (eql 7 value))
             (is (equal (list (list "MessageBox" sent)) messages)
                 "~A was sent for ~A" messages arguments)))
  (dolist (arguments '("" "5" "\"a\" \"b\" 7" "\"a\" \"b\" 10" "\"a\" \"b\" 12"
                       "\"a\" \"b\" 23" "\"a\" \"b\" 25" "\"a\" \"b\" 31"
                       "\"a\" \"b\" -2" "\"a\" \"b\" 1 5" "\"a\" \"b\" 1 -1"
                       "\"a\" \"b\" nil" "\"a\" \"b\" 1 1 T 0 0"))
    (is (fails-p (format nil "(dcl-MessageBox ~A)" arguments) 1)
        "~A was accepted" arguments)))

(test a-message-box-without-a-window
  (multiple-value-bind (value output) (without-renderer "(dcl-MessageBox \"Done\" \"Me\")")
    (is (eql 1 value))
    (is (search "Me: Done" output)))
  (multiple-value-bind (value output)
      (without-renderer "(dcl-MessageBox \"Go on?\" \"Me\" 5)")
    (is (null value))
    (is (search "Me: Go on?" output))))

(test our-messages-can-be-suppressed
  (is (search "OpenDCL" (nth-value 1 (without-renderer "(dcl-GetScreenSize)"))))
  (dolist (program '("(dcl-SuppressMessages)" "(dcl-SuppressMessages T)"
                     "(dcl-HideErrorMsgBox)"))
    (is (equal "" (nth-value 1 (without-renderer
                                (concatenate 'string program "(dcl-GetScreenSize)"))))))
  (dolist (program '("(dcl-SuppressMessages nil)" "(dcl-ShowErrorMsgBox)"))
    (is (search "OpenDCL"
                (nth-value 1 (without-renderer
                              (concatenate 'string "(dcl-SuppressMessages)" program
                                           "(dcl-GetScreenSize)")))))))

(test the-user-chooses-files-and-folders
  (loop for (arguments filter title start)
          in '(("" "All Files (*.*)|*.*" "" "")
               ("\"*.dwg\"" "*.dwg|*.dwg" "" "")
               ("\"Text|*.txt|\" \"Take\"" "Text|*.txt" "Take" "")
               ("\"Text|*.txt|more\"" "Text|*.txt" "" "")
               ("'(\"Text|*.txt\" \"Drawings|*.dwg;*.dxf\") \"Take\" \"C:/x\""
                "Text|*.txt|Drawings|*.dwg;*.dxf" "Take" "C:/x"))
        do (multiple-value-bind (value messages)
               (asked (format nil "(dcl-SelectFiles ~A)" arguments) '("a" "b"))
             (is (equal '("a" "b") value))
             (is (equal `(("SelectFiles" (,filter ,title ,start))) messages)
                 "~A was sent for ~A" messages arguments)))
  (is (null (asked "(dcl-SelectFiles)" nil)))
  (is (equal '("/x" (("SelectFolder" ("Where" "/a"))))
             (multiple-value-list
              (values-list
               (subseq (multiple-value-list
                        (asked "(dcl-SelectFolder \"Where\" \"/a\" \"/\" 65)" "/x"))
                       0 2)))))
  (is (equal '(("SelectFolder" ("Where" "/")))
             (nth-value 1 (asked "(dcl-SelectFolder \"Where\" \"\" \"/\")" nil))))
  (is (fails-p "(dcl-SelectFolder)"))
  (is (fails-p "(dcl-SelectFolder \"\")")))

(test the-names-in-a-folder
  (let ((folder (uiop:native-namestring
                 (asdf:system-relative-pathname
                  "clautolisp/autolisp-opendcl"
                  "tools/clautolisp-gui-qt/tests/files/"))))
    (flet ((names (rest)
             (without-renderer (format nil "(dcl-DirFiles ~S~A)"
                                       (substitute #\/ #\\ folder) rest))))
      (is (equal '("one.dwg" "sub" "three.txt" "two.dwg") (names "")))
      (is (equal '("one.dwg" "two.dwg") (names " \"*.dwg\"")))
      (is (null (names " \"*.none\"")))
      (is (null (without-renderer "(dcl-DirFiles \"/no/such/folder\")"))))))

(test the-linetypes-and-lineweights-to-choose-from
  (let ((*drawing-p* t))
    (multiple-value-bind (value messages) (asked "(dcl-SelectLineType)" 2)
      (destructuring-bind (title items index) (second (first messages))
        (is (stringp title))
        (is (eql -1 index))
        (is (equal '("ByLayer" "ByBlock") (mapcar #'first (subseq items 0 2))))
        (is (equal value (first (third items))))
        (is (= (length items) (length (remove-duplicates items :key #'first
                                                               :test #'string-equal))))))
    (is (string-equal "Continuous" (asked "(dcl-SelectLineType nil)" 0)))
    (is (null (asked "(dcl-GetLineType)" nil))))
  (flet ((choose (arguments answer)
           (multiple-value-bind (value messages)
               (asked (format nil "(dcl-SelectLineWeight ~A)" arguments) answer)
             (destructuring-bind (title items index) (second (first messages))
               (declare (ignore title))
               (list value (length items) (first (nth (max index 0) items)) index)))))
    (is (equal '(-3 27 "Default" 2) (choose "" 2)))
    (is (equal '(-1 27 "0.25 mm" 10) (choose "25" 0)))
    (is (equal '(-3 25 "0.25 mm" 8) (choose "25 nil" 0)))
    (is (equal '(nil 25 "Default" -1) (choose "-1 nil" nil)))))

(test the-screen
  (is (equal '(1920 1040) (asked "(dcl-GetScreenSize)" '(1920 1040))))
  (is (equal '(12d0 -3d0) (asked "(dcl-GetMouseCoords)" '(12 -3))))
  (is (null (without-renderer "(dcl-GetMouseCoords)")))
  (is (null (without-renderer "(dcl-GetDwgMouseCoords)")))
  (is (null (without-renderer "(dcl-GetFocus)")))
  (is (eq t (without-renderer "(dcl-ForceDwgRedraw)")))
  (is (eql 5d9 (asked "(dcl-GetHardDriveSize \"C:\")" 5000000000)))
  (is (equal '("C:/" "C:/" "C:\\" "/")
             (loop for drive in '("C" "C:" "C:\\\\" "/")
                   collect (first (second (first (nth-value 1 (asked (format nil "(dcl-GetHardDriveSize \"~A\")" drive)
                                                                     1))))))))
  (is (fails-p "(dcl-GetHardDriveSize \"\")")))

(test pixels-and-twips
  (loop for (program value) in '(("(dcl-XPixelsToTwips 10)" 150)
                                 ("(dcl-YPixelsToTwips -3)" -45)
                                 ("(dcl-XTwipsToPixels 150)" 10)
                                 ("(dcl-XTwipsToPixels 7)" 0)
                                 ("(dcl-XTwipsToPixels 8)" 1)
                                 ("(dcl-YTwipsToPixels -8)" -1)
                                 ("(dcl-YTwipsToPixels 0)" 0))
        do (is (eql value (without-renderer program)) "~A" program))
  (is (fails-p "(dcl-XPixelsToTwips)")))

(test colours-for-ole
  (is (eql (+ 1 (* 256 2) (* 65536 3)) (without-renderer "(dcl-GetOLEColorValue 1 2 3)")))
  (is (eql #x030201 (without-renderer "(dcl-GetOLEColorValue '(1 2 3))")))
  (multiple-value-bind (value messages) (asked "(dcl-GetOLEColorValue -16)" 255)
    (is (eql 255 value))
    (is (equal '(("GetColor" (-16))) messages)))
  (dolist (arguments '("" "\"red\"" "1 2" "1 2 256" "'(1 2)" "'(1 2 -3)" "1 2 3 4"))
    (is (fails-p (format nil "(dcl-GetOLEColorValue ~A)" arguments) 1) "~A" arguments)))

(test the-size-of-a-block
  (let ((*drawing-p* t))
    (is (equal '(30d0 40d0)
               (without-renderer
                "(entmake '((0 . \"BLOCK\") (2 . \"BOX\") (70 . 0) (10 5.0 5.0 0.0)))
                 (entmake '((0 . \"LINE\") (8 . \"0\") (10 10.0 10.0 0.0) (11 40.0 50.0 0.0)))
                 (entmake '((0 . \"ENDBLK\")))
                 (dcl-GetBlockSize \"box\")")))
    (is (null (without-renderer "(dcl-GetBlockSize \"none\")"))))
  (is (null (without-renderer "(dcl-GetBlockSize \"none\")"))))

(test other-programs-are-opened
  (loop for (program url)
          in '(("(dcl-NavigateToURL \"https://example.org/\")" "https://example.org/")
               ("(dcl-ActivateEmail \"a@example.org\")" "mailto:a@example.org")
               ("(dcl-ActivateEmail \"a@example.org\" \"Two words\")"
                "mailto:a@example.org?subject=Two%20words")
               ("(dcl-ActivateEmail \"a@example.org\" \"?subject=A&body=b\\nc\")"
                "mailto:a@example.org?subject=A&body=b%0Ac"))
        do (multiple-value-bind (value messages) (asked program t)
             (is (eq t value))
             (is (equal `(("OpenURL" (,url))) messages))))
  (is (fails-p "(dcl-NavigateToURL \"\")"))
  (is (fails-p "(dcl-ActivateEmail \"\")"))
  (is (null (without-renderer "(dcl-RegisterActiveXCtrl \"a.ocx\")"))))

(test functions-are-called-by-their-name
  (is (equal '(1 2) (without-renderer "(defun c:both () '(1 2)) (dcl-Invoke \"c:both\")")))
  (is (eql 5 (without-renderer "(defun five () 5) (dcl-InvokeFunc \"FIVE\")")))
  (is (fails-p "(dcl-Invoke \"no-such-function\")"))
  (is (fails-p "(dcl-Invoke \"\")"))
  (is (fails-p "(defun one (x) x) (dcl-Invoke \"one\")")))

(defun trace-when-idle (program &optional (seconds 2))
  "The value of trace once PROGRAM is over and clautolisp has waited for a command, for
SECONDS at most; second value: what was printed."
  (let ((value nil))
    (let ((output
            (with-output-to-string (*standard-output*)
              (call-with-opendcl
               :none
               (lambda ()
                 (evaluate (concatenate 'string "(setq trace nil)
                                          (defun note (x) (setq trace (cons x trace)))"
                                        program))
                 (loop with end = (+ (get-internal-real-time)
                                     (* seconds internal-time-units-per-second))
                       while (and (or clautolisp.autolisp-opendcl::*later-calls*
                                      clautolisp.autolisp-opendcl::*delayed-calls*)
                                  (< (get-internal-real-time) end))
                       do (opendcl-handle-pending-messages)
                          (sleep 1/100))
                 (setf value (evaluate "(reverse trace)")))))))
      (values value output))))

(test functions-are-called-later
  (is (equal '("now" "a" "b" "c")
             (trace-when-idle "(defun a () (note \"a\")) (defun b () (note \"b\"))
                               (defun c () (note \"c\"))
                               (dcl-DelayedInvoke 200 \"c\") (dcl-DelayedInvoke 0 \"a\")
                               (dcl-DelayedInvoke 100 \"b\") (note \"now\")")))
  ;; one that calls itself again, one with an error
  (multiple-value-bind (trace output)
      (trace-when-idle "(defun again () (note 1) (if (< (length trace) 3)
                                                     (dcl-DelayedInvoke 1 \"again\")))
                        (dcl-DelayedInvoke 0 \"nothing\") (dcl-DelayedInvoke 1 \"again\")")
    (is (equal '(1 1 1) trace))
    (is (search "nothing: error" output)))
  (is (fails-p "(dcl-DelayedInvoke -1 \"a\")"))
  (is (fails-p "(dcl-DelayedInvoke 1 \"\")"))
  (is (fails-p "(dcl-DelayedInvoke 1)")))

(test functions-are-called-while-a-form-is-modal
  (call-with-user
   '((:wait 600) (:click "Main" "Go"))
   (lambda ()
     (evaluate "(setq trace nil)
                (defun later () (setq trace (cons 'later trace)))
                (defun c:Main/Go#OnClicked (/)
                  (setq trace (cons 'go trace)) (dcl-Form-Close Demo/Main 7))
                (dcl-DelayedInvoke 50 \"later\")")
     (is (eql 7 (evaluate "(dcl-Form-Show Demo/Main)")))
     (is (equal t (evaluate "(equal trace '(go later))"))))))

(test text-is-typed-on-the-command-line
  (is (equal '("now" "a" (1 2))
             (trace-when-idle "(dcl-SendString \"(note \\\"a\\\") (note '(1 \")
                               (dcl-SendString \"2)) \") (note \"now\")")))
  (is (equal '("a)" "b\\" "c")
             (trace-when-idle "(dcl-SendString \"(note \\\"a)\\\") (note \\\"b\\\\\\\\\\\" ; )\\n)(note \\\"c\\\")\\n\")")))
  ;; what is not complete is kept
  (is (equal '(1 2) (trace-when-idle "(defun later () (dcl-SendString \"2) \"))
                                      (dcl-DelayedInvoke 20 \"later\")
                                      (dcl-SendString \"(note 1)(note \")")))
  (let ((*drawing-p* t))
    ;; a line of two segments, then another one
    (is (equal '(3)
               (trace-when-idle
                "(dcl-SendString \"_LINE 0,0 1,0 1,1  _LINE \")
                 (dcl-SendString \"(list 5 5) 6,6\\n\\n(note (sslength (ssget \\\"_X\\\" '((0 . \\\"LINE\\\"))))) \")")))
    ;; Esc
    (is (equal '(nil)
               (trace-when-idle
                "(dcl-SendString \"_LINE 0,0 1,0 \\003(note (ssget \\\"_X\\\")) \")"))))
  (is (search "error" (nth-value 1 (trace-when-idle "(dcl-SendString \"(car 5) \")")))))

(test waiting-for-a-command-does-first-what-was-sent
  (with-opendcl (:none)
    (evaluate "(defun c:x () (setq done T)) (dcl-SendString \"(c:x) \")")
    (is (not (eq :eof (opendcl-wait-for-input (make-string-input-stream "x")))))
    (is (eq t (evaluate "done")))))

(test opendcl-about-itself
  (is (eql 10.1d0 (without-renderer "(dcl-GetVersion)")))
  (is (equal "10.1.2.3" (without-renderer "(dcl_getversionex)")))
  (is (null (without-renderer "(dcl-UpdateCheck)")))
  (is (eq t (without-renderer "(dcl-SetAutoUpdateCheck nil)")))
  (is (null (without-renderer "(dcl-SetAutoUpdateCheck)")))
  (is (null (without-renderer "(dcl-SetCmdBarFocus)")))
  (is (eq t (without-renderer "(dcl-Project-Load project) (setq before Demo/Main)
                               (setq Demo/Main 5) (dcl-UpdateVarNames)
                               (equal before Demo/Main)")))
  (is (equal "Demo" (without-renderer "(dcl_LoadProject project)"))))

(test the-qt-program-asks-and-tells
  (call-with-user
   '((:wait 50) (:click "Main" "Go") (:answer "Sure" "No"))
   (lambda ()
     (evaluate "(defun c:Main/Go#OnClicked (/)
                  (setq focus (dcl-GetFocus)
                        answer (dcl-MessageBox \"Is it?\" \"Sure\" 5 3))
                  (dcl-Form-Close Demo/Main 7))")
     (is (eql 7 (evaluate "(dcl-Form-Show Demo/Main)")))
     (is (equal '("Demo" "Main" "Go") (evaluate "focus")))
     (is (eql 7 (evaluate "answer")))
     (is (equal '(t t) (mapcar #'plusp (evaluate "(dcl-GetScreenSize)"))))
     (is (equal '(t t) (mapcar #'floatp (evaluate "(dcl-GetMouseCoords)"))))
     (is (plusp (evaluate "(dcl-GetHardDriveSize \"/\")")))
     (is (eql 255 (evaluate "(dcl-GetOLEColorValue 1)")))
     (is (null (evaluate "(dcl-GetFocus)"))))))
