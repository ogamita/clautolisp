;;;; renderer-tests.lisp -- programs whose forms are shown by another program:
;;;; how it is started and ended, then the real one, clautolisp-gui-qt, with a
;;;; script in place of the user.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun integer-property (name value)
  (property (property-number name) 1 (u 4 value)))

(defun flag-property (name value)
  (property (property-number name) 4 (u 4 (if value 1 0))))

(defun placed (left top width height)
  (mapcar #'integer-property '("Left" "Top" "Width" "Height")
          (list left top width height)))

(defun name-property (name)
  (property 1 2 (wide name)))

(defun shown-project ()
  "A project Demo: the modal dialog Main, with a text box and a button; the
modeless dialog Tools, with a text box and a check box."
  (project
   (list
    (form 0 "main" "" -1
          (list (control 1 1 (list (name-property "Main")
                                   (integer-property "Width" 200)
                                   (integer-property "Height" 100)
                                   (event "OK" "c:Main#OnOk")
                                   (event "CancelClose" "c:Main#OnCancelClose")))
                (control 6 2 (list* (name-property "Name")
                                    (text-property "Text" "nobody")
                                    (event "EditChanged" "c:Main/Name#Changed")
                                    (placed 10 10 180 20)))
                (control 3 3 (list* (name-property "Go")
                                    (text-property "Caption" "Go")
                                    (event "Clicked" "c:Main/Go#OnClicked")
                                    (placed 10 40 80 25)))))
    (form 1 "tools" "" -1
          (list (control 1 1 (list (name-property "Tools")
                                   (integer-property "Width" 200)
                                   (integer-property "Height" 100)))
                (control 6 2 (list* (name-property "Note")
                                    (text-property "Text" "")
                                    (placed 10 10 180 20)))
                (control 7 3 (list* (name-property "Snap")
                                    (text-property "Caption" "Snap")
                                    (integer-property "Value" 0)
                                    (event "Clicked" "c:Tools/Snap#OnClicked")
                                    (placed 10 40 80 20))))))
   '()))

(defun call-with-program (command function &optional (project (shown-project)))
  "Call FUNCTION in a fresh session, with PROJECT loaded and its forms shown by
the program COMMAND."
  (call-with-opendcl
   :none
   (lambda ()
     (let ((*opendcl-renderer-function* (make-opendcl-renderer-function command)))
       (evaluate "(dcl-Project-Load project)")
       (unwind-protect (funcall function)
         (disconnect-renderer))))
   project))

(defun shell-p ()
  (probe-file "/bin/sh"))

(test a-program-that-says-nothing-is-given-up
  (if (not (shell-p))
      (skip "no /bin/sh here")
      (loop for (command patience said)
              ;; as a renderer that only knows DCL; one that is not there
              in '(("cat >/dev/null" 1/2 "does not answer")
                   ("exec /no/such/program 2>/dev/null" 20 "ended without a word")
                   (("/no/such/program") 20 ""))
            do (call-with-program
                command
                (lambda ()
                  (let* ((clautolisp.autolisp-opendcl::*renderer-patience* patience)
                         (output (with-output-to-string (*standard-output*)
                                   (is (null (evaluate
                                              "(dcl-Form-Show Demo/Main)"))))))
                    (is (search "OpenDCL" output))
                    (is (search said output))
                    (is (null (evaluate "(dcl-Form-IsActive Demo/Main)")))))))))

(defun qt-renderer ()
  "The file of clautolisp-gui-qt when it is built from its present sources."
  (flet ((file (name)
           (asdf:system-relative-pathname
            "clautolisp/autolisp-opendcl"
            (concatenate 'string "tools/clautolisp-gui-qt/" name))))
    (let ((program (probe-file (file "build/clautolisp-gui-qt"))))
      (and program
           (shell-p)
           (loop for source in (directory (file "source/*.*"))
                 always (<= (file-write-date source) (file-write-date program)))
           (uiop:native-namestring program)))))

(defun call-with-user (script function &optional (project (shown-project)))
  "CALL-WITH-PROGRAM with the real renderer, where SCRIPT, a list of the actions
of player.hpp, stands for the user. A minute after the last one the renderer ends, so
that a form that nobody closes makes the test fail instead of last for ever."
  (let ((program (qt-renderer)))
    (if (null program)
        (skip "clautolisp-gui-qt is not built, or not from its present sources")
        (uiop:with-temporary-file (:pathname file :stream out :external-format :utf-8)
          (dolist (action (append script '((:wait 60000) (:quit))))
            (clautolisp.autolisp-dcl:write-sexp-message action out))
          (close out)
          (call-with-program
           (format nil "QT_QPA_PLATFORM=offscreen exec '~A' --act '~A' 2>/dev/null"
                   program (uiop:native-namestring file))
           function project)))))

(test the-qt-renderer-shows-a-modal-form
  (call-with-user
   '((:type "Main" "Name" "Zoé") (:close "Main") (:click "Main" "Go"))
   (lambda ()
     (evaluate "(setq trace nil)
                (defun note (x) (setq trace (cons x trace)))
                (defun c:Main/Name#Changed (text /) (note text))
                (defun c:Main#OnCancelClose (reason /) (note (list 'stay reason)) T)
                (defun c:Main/Go#OnClicked (/)
                  (note (dcl-Control-GetText Demo/Main/Name))
                  (note (dcl-Form-Close Demo/Main 7)))")
     (is (eql 7 (evaluate "(dcl-Form-Show Demo/Main 12 34)")))
     (is (equal '("Z" "Zo" "Zoé" "stay" "Zoé" (12d0 34d0))
                (mapcar (lambda (item)
                          (if (and (consp item) (not (numberp (first item))))
                              "stay"
                              item))
                        (evaluate "(reverse trace)")))))))

(test the-qt-renderer-lets-ok-give-another-status
  (call-with-user
   '((:key "Main" :enter) (:next "Main") (:key "Main" :enter))
   (lambda ()
     (evaluate "(defun c:Main#OnCancelClose (reason /) nil)
                (defun c:Main#OnOk (/) (dcl-Form-Close Demo/Main 9))")
     (let ((*standard-output* (make-broadcast-stream)))
       (is (eql 9 (evaluate "(dcl-Form-Show Demo/Main)")))
       (evaluate "(defun c:Main#OnOk (/) nil)")
       (is (eql 1 (evaluate "(dcl-Form-Show Demo/Main)")))))))

(test the-qt-renderer-does-not-hold-the-program-with-a-modeless-form
  ;; Typing says nothing but changes of a property: they must not make
  ;; clautolisp wait for an event.
  (call-with-user
   '((:type "Tools" "Note" "abc") (:wait 200) (:click "Tools" "Snap"))
   (lambda ()
     (evaluate "(setq seen nil)
                (defun c:Tools/Snap#OnClicked (value /) (setq seen value))
                (setq number (dcl-Form-Show Demo/Tools))")
     (is (equal '(1 t) (evaluate "(list number (dcl-Form-IsActive Demo/Tools))")))
     (loop repeat 500
           until (evaluate "seen")
           do (opendcl-handle-pending-messages)
              (sleep 1/50))
     (is (equal '(1 "abc" 1)
                (evaluate "(list seen
                                 (dcl-Control-GetText Demo/Tools/Note)
                                 (dcl-Control-GetValue Demo/Tools/Snap))")))
     ;; the user types nothing, then ends the input
     (is (eq :eof (opendcl-wait-for-input
                   (make-concatenated-stream (make-string-input-stream "")))))
     (is (eq :ready (opendcl-wait-for-input (make-string-input-stream "x"))))
     (is (equal '(t nil)
                (evaluate "(list (not (null (dcl-Form-Close Demo/Tools)))
                                 (dcl-Form-IsActive Demo/Tools))"))))))
