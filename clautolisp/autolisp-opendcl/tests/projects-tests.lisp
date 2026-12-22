;;;; projects-tests.lisp -- projects in base 64, the pictures of a project, the
;;;; handlers that are called later, and the last events.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun base64 (project)
  (clautolisp.autolisp-opendcl::octets-to-base64 (odcl-file project)))

(defun small-project (&rest options)
  (apply #'project (list (form 0 "main" "" -1
                               (list (control 1 1 (list (name-property "Main"))))))
         '() options))

(defun values-with-text (text program)
  "The value of PROGRAM, where the variable text is TEXT."
  (call-with-opendcl
   :none
   (lambda ()
     (evaluate (format nil "(setq text ~S)" text))
     (evaluate "(defun lines (text / i all) ; without the ends of the lines
                  (while (setq i (vl-string-search (chr 13) text))
                    (setq all (cons (substr text 1 i) all) text (substr text (+ i 3))))
                  (reverse (cons text all)))")
     (evaluate program))
   (small-project)))

(test a-project-is-imported-from-base-64
  (let ((text (base64 (small-project))))
    (is (equal '("Demo" "Main" "Other" ("Demo" "Other") t nil)
               (values-with-text
                text "(list (dcl-Project-Import text) (dcl-Control-GetName Demo/Main)
                            (dcl-Project-Import (list (substr text 1 20) (substr text 21))
                                                \"\" \"Other\")
                            (dcl-GetProjects)
                            (= text (apply 'strcat (lines (dcl-Project-Export \"Demo\"))))
                            (= text (apply 'strcat (lines (dcl-Project-Export \"Other\")))))")))
    ;; what is imported replaces what has the same key
    (is (equal '("Demo") (values-with-text
                          text "(dcl-Project-Import text) (dcl-Project-Import text)
                                (dcl-GetProjects)")))))

(test what-is-no-project-is-not-imported
  (dolist (text (list "" "hello" (subseq (base64 (small-project)) 0 60)
                      (base64 (project '() '()))))
    (let ((*standard-output* (make-broadcast-stream)))
      (is (null (values-with-text text "(dcl-Project-Import text)")) "~S" text))))

(test an-imported-project-can-have-a-password
  (is (equal '("Demo" nil nil 1 nil)
             (values-with-text
              (base64 (small-project))
              "(list (dcl-Project-Import text \"secret\") (dcl-Project-GetForms \"Demo\")
                     (dcl-Project-Export \"Demo\" \"other\")
                     (length (dcl-Project-GetForms \"Demo\" \"secret\"))
                     (null (dcl-Project-Export \"Demo\" \"secret\")))")))
  (is (equal '("Demo" nil)
             (values-with-text (base64 (small-project :password "x"))
                               "(list (dcl-Project-Import text)
                                      (dcl-Project-Export \"Demo\"))"))))

(test a-project-is-loaded-from-a-lsp-file
  (dolist (format '(:latin-1 :utf-16))
    (uiop:with-temporary-file (:pathname file :type "odcl.lsp" :stream out
                               :element-type '(unsigned-byte 8))
      (let ((text (format nil "'(\"~A\"~%\"~A\")" (subseq (base64 (small-project)) 0 40)
                          (subseq (base64 (small-project)) 40))))
        (when (eq format :utf-16) (write-sequence '(#xFF #xFE) out))
        (loop for character across text
              do (write-byte (char-code character) out)
                 (when (eq format :utf-16) (write-byte 0 out))))
      (close out)
      (is (equal "Demo" (values-with-text (uiop:native-namestring file)
                                          "(dcl-Project-Load text)"))
          "~A" format))))

(defun project-with-pictures ()
  (flet ((picture (id type &rest data) (list (u 4 8) (u 4 id) (u 2 type) data)))
    (project (list (form 0 "main" "" -1
                         (list (control 1 1 (list (name-property "Main"))))))
             (list (picture 103 1 (make-list 18 :initial-element 0)
                            (u 4 #x746C) (u 4 (length (octets (bitmap 9 5)))) (bitmap 9 5))
                   (picture 101 3 (images 1 16 16))))))

(test the-pictures-of-a-project-are-known
  (uiop:with-temporary-file (:pathname file :type "bmp")
    (call-with-opendcl
     :none
     (lambda ()
       (evaluate (format nil "(dcl-Project-Load project) (setq file ~S)"
                         (uiop:native-namestring file)))
       (is (equal '((101 103) (9 5) (16 16) nil t t nil)
                  (let ((*standard-output* (make-broadcast-stream)))
                    (evaluate "(list (dcl-Project-GetPictures \"Demo\")
                                     (dcl-Project-GetPictureSize \"Demo\" 103)
                                     (dcl-Project-GetPictureSize \"Demo\" 101)
                                     (dcl-Project-GetPictureSize \"Demo\" 7)
                                     (dcl-Project-ExportPicture \"Demo\" 103 file)
                                     (dcl-Project-ExportPicture \"Demo\" 101 (strcat file \".ico\"))
                                     (dcl-Project-ExportPicture \"Demo\" 7 file))"))))
       (with-open-file (in file :element-type '(unsigned-byte 8))
         (let ((written (make-array (file-length in))))
           (read-sequence written in)
           (is (equalp (octets (bitmap 9 5)) written)))))
     (project-with-pictures))))

(defun later-project (type)
  "The form Main, of TYPE, whose button Now calls its handler at once and Later when
clautolisp waits for a command."
  (project (list (form type "main" "" -1
                       (list (control 1 1 (list (name-property "Main")
                                                (integer-property "EventInvoke" 1)
                                                (event "Initialize" "c:Start")
                                                (event "Close" "c:End")))
                             (control 3 2 (list (name-property "Now")
                                                (integer-property "EventInvoke" 0)
                                                (event "Clicked" "c:Now")))
                             (control 3 3 (list (name-property "Later")
                                                (integer-property "EventInvoke" 1)
                                                (event "Clicked" "c:Later"))))))
           '()))

(defparameter *later-handlers*
  "(dcl-Project-Load project) (setq trace nil)
   (defun note (x) (setq trace (append trace (list x))))
   (defun c:Start (/) (note 'start)) (defun c:Now (/) (note 'now))
   (defun c:Later (/) (note 'later)) (defun c:End (x y /) (note (list x y)))
   (dcl-Form-Show Demo/Main)")

(test the-property-event-invoke-says-when-a-handler-is-called
  (loop for (type expected) in '((1 "(START NOW NOW LATER LATER (3 4))")
                                 (0 "(START LATER NOW LATER NOW (3 4))"))
        do (call-with-opendcl
            '((:event 1 3 "Clicked" ()) (:event 1 2 "Clicked" ())
              (:event 1 3 "Clicked" ()) (:event 1 2 "Clicked" ())
              (:form-closed 1 2 (3 4)))
            (lambda ()
              (evaluate *later-handlers*)
              (opendcl-handle-pending-messages)
              (is (equal expected (evaluate "(vl-prin1-to-string trace)"))))
            (later-project type))))

(defun events-project ()
  "The modeless form Main with a text box of one line, one of several and a list box."
  (project
   (list
    (form 1 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 200)
                              (integer-property "Height" 200)
                              (event "MouseEntered" "c:In")
                              (event "MouseMovedOff" "c:Out")))
           (control 6 2 (list* (name-property "Line")
                               (integer-property "FilterStyle" 0)
                               (event "KeyDown" "c:Down") (event "KeyUp" "c:Up")
                               (event "ReturnPressed" "c:Return")
                               (event "MouseMove" "c:Move")
                               (placed 10 10 100 20)))
           (control 6 3 (list* (name-property "Lines")
                               (integer-property "FilterStyle" 8)
                               (event "MouseMove" "c:Move")
                               (placed 10 40 100 60)))
           (control 10 4 (list* (name-property "List")
                                (event "MouseMove" "c:Move")
                                (placed 10 110 100 60))))))
   '()))

(test the-qt-renderer-sends-the-keys-and-the-mouse
  (call-with-user
   '((:enter "Main") (:click "Main" "Line") (:key "Main" :left)
     (:move "Main" "Line" 3 4) (:move "Main" "Lines" 5 6) (:move "Main" "List" 7 8)
     (:leave "Main") (:key "Main" :enter))
   (lambda ()
     (evaluate "(dcl-Project-Load project) (setq trace nil)
                (defun note (x) (setq trace (append trace (list x))))
                (defun c:In (/) (note 'in)) (defun c:Out (/) (note 'out))
                (defun c:Down (key count flags /) (note (list 'down (ascii key) count)))
                (defun c:Up (key count flags /) (note (list 'up (ascii key) count)))
                (defun c:Return (/) (note 'return))
                (defun c:Move (flags x y /) (note (list flags x y)))
                (dcl-Form-Show Demo/Main)")
     (loop repeat 500
           while (evaluate "(dcl-Form-IsActive Demo/Main)")
           do (opendcl-handle-pending-messages)
              (sleep 1/50))
     (is (equal "(IN (DOWN 37 1) (UP 37 1) (0 3 4) (0 5 6) (0 7 8) OUT RETURN (DOWN 13 1))"
                (evaluate "(vl-prin1-to-string trace)"))))
   (events-project)))
