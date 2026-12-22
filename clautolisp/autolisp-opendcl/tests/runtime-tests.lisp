;;;; runtime-tests.lisp -- AutoLISP programs that use the dcl-* functions, with
;;;; a renderer that says what the test wrote.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun runtime-project ()
  "A project Demo: the modal dialog Main, with a text box and a button; the
palette Tools, with a check box."
  (flet ((name (text) (property 1 2 (wide text))))
    (project
     (list
      (form 0 "main" "" -1
            (list (control 1 1 (list (name "Main")
                                     (property 39 2 (wide "Hello"))
                                     (event "Initialize" "c:Demo/Main#OnInitialize")
                                     (event "CancelClose" "c:Demo/Main#OnCancelClose")
                                     (event "OK" "c:Demo/Main#OnOk")
                                     (event "Close" "c:Demo/Main#OnClose")))
                  (control 6 2 (list (name "Name")
                                     (text-property "Text" "nobody")
                                     (property 6 10 (u 4 #x8000000F))))
                  (control 3 3 (list (name "Ok")
                                     (text-property "Caption" "OK")
                                     (property 27 4 (u 4 1))
                                     (event "Clicked" "c:Demo/Main/Ok#OnClicked")))))
      (form 6 "tools" "" -1
            (list (control 1 1 (list (name "Tools")
                                     (text-property "VarName" "MyTools")))
                  (control 7 2 (list (name "Snap")
                                     (event "Clicked" "c:Demo/Tools/Snap#OnClicked")))))
      (form 1 "tabs" "" -1
            (list (control 1 1 (list (name "Tabs")))
                  (control 14 2 (list (name "Strip")))))
      ;; tab pages: no name, the :id of the form, and numbers that it has too
      (form 4 "tabs" "tabs" 0
            (list (control 1 1 (list (event "Initialize" "c:Demo/Tabs#OnInitialize")))
                  (control 3 2 (list (name "Apply")
                                     (text-property "Caption" "Apply")
                                     (event "Clicked" "c:Demo/Tabs/Apply#OnClicked")))))
      (form 4 "tabs" "tabs" 1
            (list (control 1 1 '())
                  (control 3 2 (list (name "Undo")
                                     (text-property "Caption" "Undo"))))))
     '())))

(defun property-number (name)
  (loop for number being the hash-keys
          of clautolisp.autolisp-opendcl::*opendcl-property-names*
            using (hash-value value)
        when (string= name value) return number))

(defun text-property (name text)
  (property (property-number name) 2 (wide text)))

(defun event (name handler)
  (property (property-number name) 6 (wide handler)))

(defvar *renderer-output*)
(defvar *drawing-p* nil "Whether the programs of a test have a drawing.")

(defun evaluate (text)
  "The value of the AutoLISP program TEXT, with Lisp strings and T."
  (labels ((simplify (value)
             (cond ((typep value 'clautolisp.autolisp-runtime:autolisp-string)
                    (clautolisp.autolisp-runtime:autolisp-string-value value))
                   ((eq value (clautolisp.autolisp-runtime:autolisp-true-symbol)) t)
                   ((consp value) (cons (simplify (car value))
                                        (simplify (cdr value))))
                   (t value))))
    (simplify
     (clautolisp.autolisp-runtime:autolisp-eval-progn
      (clautolisp.autolisp-runtime:read-runtime-from-string text)
      (clautolisp.autolisp-runtime:default-evaluation-context)))))

(defun error-of (text)
  "The message of the AutoLISP error the program TEXT ends with."
  (handler-case (progn (evaluate text) nil)
    (clautolisp.autolisp-runtime:autolisp-runtime-error (condition)
      (clautolisp.autolisp-runtime:autolisp-runtime-error-message condition))))

(defun renderer-messages ()
  (messages-in (get-output-stream-string *renderer-output*)))

(defun call-with-opendcl (renderer-script function
                          &optional (project (runtime-project)))
  "Call FUNCTION in a fresh session with the dcl-* functions, and PROJECT set to
the file of PROJECT, the project Demo. The renderer says RENDERER-SCRIPT; there is none
when it is :NONE."
  (uiop:with-temporary-file (:pathname pathname :stream out :type "odcl"
                             :element-type '(unsigned-byte 8))
    (write-sequence (odcl-file project) out)
    (close out)
    (clautolisp.autolisp-runtime:reset-default-evaluation-context)
    (let* ((*renderer-output* (make-string-output-stream))
           (clautolisp.autolisp-opendcl::*projects* '())
           (clautolisp.autolisp-opendcl::*active-forms* '())
           (clautolisp.autolisp-opendcl::*form-count* 0)
           (clautolisp.autolisp-opendcl::*channel* nil)
           (clautolisp.autolisp-opendcl::*renderer-end-function* nil)
           (clautolisp.autolisp-opendcl::*renderer-projects* '())
           (clautolisp.autolisp-opendcl::*later-calls* '())
           (clautolisp.autolisp-opendcl::*delayed-calls* '())
           (clautolisp.autolisp-opendcl::*command-text* "")
           (clautolisp.autolisp-opendcl::*command-values* '())
           (clautolisp.autolisp-opendcl::*messages-suppressed-p* nil)
           (*opendcl-renderer-function*
             (unless (eq renderer-script :none)
               (lambda ()
                 (values (apply #'lines '(:opendcl-hello 1 (:modal))
                                renderer-script)
                         *renderer-output*)))))
      (clautolisp.autolisp-runtime:without-builtin-layer-hooks
        (clautolisp.autolisp-builtins-core:install-core-builtins)
        (install-opendcl-functions)
        (when *drawing-p*
          (clautolisp.autolisp-runtime:set-runtime-session-host
           (clautolisp.autolisp-runtime:evaluation-context-session
            (clautolisp.autolisp-runtime:default-evaluation-context))
           (clautolisp.cador:make-cador)))
        (clautolisp.autolisp-runtime:set-autolisp-symbol-value
         (clautolisp.autolisp-runtime:intern-autolisp-symbol "PROJECT")
         (clautolisp.autolisp-runtime:make-autolisp-string
          (substitute #\/ #\\ (uiop:native-namestring pathname))))
        (funcall function)))))

(defmacro with-opendcl ((&rest renderer-script) &body body)
  `(call-with-opendcl ',(if (equal renderer-script '(:none))
                            :none
                            renderer-script)
                      (lambda () ,@body)))

(test a-project-is-loaded-once-and-gives-its-forms
  (with-opendcl (:none)
    (is (equal "Demo" (evaluate "(dcl-Project-Load project)")))
    (is (equal '("Demo") (evaluate "(dcl-GetProjects)")))
    (is (equal '("Main" "Tools" "Tabs" nil nil)
               (evaluate "(mapcar 'dcl-Control-GetName (dcl-Project-GetForms \"demo\"))")))
    (is (eq t (evaluate "(equal Demo/Main (car (dcl-Project-GetForms \"Demo\")))")))
    (is (eq t (evaluate "(and (equal Demo/Main Demo_Main) (= 'ENAME (type MyTools)))")))
    (is (null (evaluate "Demo/Tools")))
    ;; the same again, then under another key
    (is (equal "Demo" (evaluate "(setq before Demo/Main) (dcl-Project-Load project)")))
    (is (eq t (evaluate "(equal before Demo/Main)")))
    (is (equal "Other" (evaluate "(dcl-Project-Load project nil \"Other\")")))
    (is (equal '("Demo" "Other") (evaluate "(dcl-GetProjects)")))
    ;; reloading makes new forms
    (is (equal "Demo" (evaluate "(dcl-Project-Load project T)")))
    (is (null (evaluate "(equal before Demo/Main)")))
    (is (eq t (evaluate "(dcl-Project-Unload \"Demo\")")))
    (is (equal '(nil "Other") (evaluate "(cons Demo/Main (dcl-GetProjects))")))))

(test a-project-that-cannot-be-loaded-is-nil
  (with-opendcl (:none)
    (let ((said (with-output-to-string (*standard-output*)
                  (is (null (evaluate "(dcl-Project-Load \"no-such-project\")"))))))
      (is (search "no-such-project" said)))))

(test properties-are-read-and-set-without-a-renderer
  (with-opendcl (:none)
    (evaluate "(dcl-Project-Load project)")
    (is (equal "nobody"
               (evaluate "(dcl-Control-GetText \"Demo\" \"Main\" \"Name\")")))
    (is (equal "nobody"
               (evaluate "(dcl_Control_GetProperty \"Demo\" \"Main\" \"Name\" \"text\")")))
    (is (eq t (evaluate "(dcl-Control-SetText \"Demo\" \"Main\" \"Name\" \"me\")")))
    (is (equal "me" (evaluate "(dcl-Control-GetText \"Demo\" \"Main\" \"Name\")")))
    (is (eq t (evaluate "(dcl-Control-SetProperty \"Demo\" \"Main\" \"Ok\"
                           '(\"Caption\" \"Go\"))")))
    (is (equal "Go" (evaluate "(dcl-Control-GetCaption \"Demo\" \"Main\" \"Ok\")")))
    ;; a colour is a LONG
    (is (equal -2147483633
               (evaluate "(dcl-Control-GetCaption \"Demo\" \"Main\" \"Name\")")))
    (is (equal "Main" (evaluate "(dcl-Control-GetName Demo/Main)")))
    (is (equal '("Form" "TextBox" "TextButton")
               (evaluate "(cons (dcl-Control-GetControlType Demo/Main)
                                (mapcar 'dcl-Control-GetControlType
                                        (dcl-Form-GetControls Demo/Main)))")))
    (is (equal '("(Name)" "Caption" "Clicked")
               (remove-if-not (lambda (name)
                                (member name '("(Name)" "Caption" "Clicked")
                                        :test #'string=))
                              (evaluate "(dcl-Control-GetProperties \"Demo\" \"Main\" \"Ok\")"))))))

(test wrong-arguments-are-autolisp-errors
  (with-opendcl (:none)
    (evaluate "(dcl-Project-Load project)")
    (loop for (program part)
            in '(("(dcl-Project-Load)" "too few")
                 ("(dcl-Project-Load 12)" "a string is expected")
                 ("(dcl-Project-Load project nil \"a\" 1)" "too many")
                 ("(dcl-Project-Unload \"Nope\")" "no project Nope")
                 ("(dcl-Form-Show nil)" "argument 0: the form or control is nil")
                 ("(dcl-Form-Show \"Demo\" \"Nope\")" "no form Demo/Nope")
                 ("(dcl-Form-Show Demo/Main 1)" "too few")
                 ("(dcl-Form-Close Demo/Main)" "not active")
                 ("(dcl-Control-GetText Demo/Main)" "Text is not a property of Demo/Main")
                 ("(dcl-Control-SetText \"Demo\" \"Main\" \"Name\" 3)"
                  "argument 3")
                 ("(dcl-Control-SetText \"Demo\" \"Main\" \"Name\")" "too few"))
          do (let ((message (error-of program)))
               (is (and message (search part message))
                   "~A: ~S" program message)))
    (is (null (evaluate "(dcl-Form-IsActive nil)")))))

(test without-a-renderer-a-form-is-not-shown-and-the-user-is-told
  (with-opendcl (:none)
    (evaluate "(dcl-Project-Load project)")
    (let ((said (with-output-to-string (*standard-output*)
                  (is (null (evaluate "(dcl-Form-Show Demo/Main)"))))))
      (is (search "Demo/Main cannot be shown" said)))
    (is (null (evaluate "(dcl-Form-IsActive Demo/Main)")))))

(defparameter *program* "
(dcl-Project-Load project)
(setq trace nil)
(defun note (what) (setq trace (append trace (list what))))
(defun c:Demo/Main#OnInitialize (/)
  (note (list \"init\" (dcl-Form-IsActive Demo/Main)))
  (dcl-Control-SetText Demo/Main/Name \"you\"))
(defun c:Demo/Main/Ok#OnClicked (/)
  (note (list \"ok\" (dcl-Control-GetText Demo/Main/Name)))
  (note (dcl-Form-Close Demo/Main 7)))
(defun c:Demo/Main#OnClose (x y /) (note (list \"close\" x y)))
(defun c:Demo/Main#OnCancelClose (reason /)
  (note (list \"cancel?\" reason (dcl-Control-GetText Demo/Main/Name)))
  (= (dcl-Control-GetText Demo/Main/Name) \"stay\"))
")

(test a-modal-form-lives-until-its-button-closes-it
  (with-opendcl ((:property-changed 1 2 "Text" "me")
                 (:event 1 3 "Clicked" nil)
                 (:reply 1 (:ok (30 40))))
    (is (eql 7 (evaluate (concatenate 'string *program*
                                      "(dcl-Form-Show Demo/Main 10 20)"))))
    (is (equal '(("init" t) ("ok" "me") ("close" 30 40) (30d0 40d0))
               (evaluate "trace")))
    ;; what the user typed is still there, the variables of the controls not
    (is (equal '("me" nil nil)
               (evaluate "(list (dcl-Control-GetText \"Demo\" \"Main\" \"Name\")
                                Demo/Main/Name
                                (dcl-Form-IsActive Demo/Main))")))
    (let ((messages (renderer-messages)))
      (is (equal '(:opendcl-hello :project-load :form-open :property-set
                   :form-show :request)
                 (mapcar #'first messages)))
      (is (equal '((:form-open 1 "Demo" 0 (10 20))
                   (:property-set 1 2 "Text" "you")
                   (:form-show 1)
                   (:request 1 :form-close 1 7))
                 (nthcdr 2 messages))))))

(test the-user-closes-a-modal-form-when-cancelclose-lets-them
  (with-opendcl ((:property-changed 1 2 "Text" "stay")
                 (:request 1 :event 1 0 "CancelClose" (1))
                 (:property-changed 1 2 "Text" "go")
                 (:request 2 :event 1 0 "CancelClose" (1))
                 (:form-closed 1 2 (5 6)))
    (is (eql 2 (evaluate (concatenate 'string *program*
                                      "(dcl-Form-Show \"Demo\" \"Main\")"))))
    (is (equal '(("init" t) ("cancel?" 1 "stay") ("cancel?" 1 "go")
                 ("close" 5 6))
               (evaluate "trace")))
    (is (equal '((:reply 1 (:ok t)) (:reply 2 (:ok nil)))
               (remove :reply (renderer-messages)
                       :key #'first :test-not #'eq)))))

(test form-close-in-the-handler-of-ok-gives-the-status
  ;; The renderer has closed the form already: it refuses the request.
  (with-opendcl ((:event 1 0 "Ok" nil)
                 (:reply 1 (:error :no-such-form "Form 1 is closed."))
                 (:form-closed 1 1 (5 6))
                 (:form-closed 2 1 nil))
    (evaluate "(dcl-Project-Load project)
               (defun c:Demo/Main#OnOk (/) (dcl-Form-Close Demo/Main 9))")
    (let ((*standard-output* (make-broadcast-stream)))
      (is (eql 9 (evaluate "(dcl-Form-Show Demo/Main)")))
      (is (eql 1 (evaluate "(dcl-Form-Show Demo/Main)"))))))

(test a-form-shown-again-has-the-values-it-was-left-with
  (with-opendcl ((:property-changed 1 2 "Text" "first")
                 (:form-closed 1 1 nil)
                 (:form-closed 2 1 nil))
    (evaluate "(dcl-Project-Load project) (dcl-Form-Show Demo/Main)")
    (renderer-messages)
    (is (eql 1 (evaluate "(dcl-Form-Show Demo/Main)")))
    ;; the project is not sent twice
    (is (equal '((:form-open 2 "Demo" 0 nil)
                 (:property-set 2 2 "Text" "first")
                 (:form-show 2))
               (renderer-messages)))))

(test a-modeless-form-returns-at-once-and-its-events-come-later
  (with-opendcl ((:event 1 2 "Clicked" (1))
                 (:event 1 2 "Clicked" (0))
                 (:reply 1 (:ok nil))
                 (:event 1 2 "Clicked" (1)))
    (evaluate "(dcl-Project-Load project) (setq seen nil)
               (defun c:Demo/Tools/Snap#OnClicked (value /)
                 (setq seen (cons value seen)))")
    (is (eql 1 (evaluate "(dcl-Form-Show MyTools)")))
    (is (null (evaluate "seen")))
    (is (eq t (evaluate "(dcl-Form-IsActive MyTools)")))
    (is (equal '(0d0 0d0) (evaluate "(dcl-Form-Close MyTools)")))
    ;; events of a closed form are for nobody
    (opendcl-handle-pending-messages)
    (is (null (evaluate "seen")))))

(test pending-events-of-a-modeless-form-are-handled-on-demand
  (with-opendcl ((:event 1 2 "Clicked" (1)) (:form-closed 1 2 nil))
    (evaluate "(dcl-Project-Load project) (setq seen nil)
               (defun c:Demo/Tools/Snap#OnClicked (value /)
                 (setq seen (cons value seen)))
               (dcl-Form-Show MyTools)")
    (opendcl-handle-pending-messages)
    (is (equal '((1) nil) (evaluate "(list seen (dcl-Form-IsActive MyTools))")))))

(test the-controls-of-a-tab-page-belong-to-its-form
  (with-opendcl ((:event 2 2 "Clicked" nil) (:form-closed 1 2 (0 0)))
    (evaluate "(dcl-Project-Load project)
               (defun c:Demo/Tabs#OnInitialize (/)
                 (dcl-Control-SetCaption Demo/Tabs/Apply \"Do\"))
               (defun c:Demo/Tabs/Apply#OnClicked (/) (setq seen T))")
    (is (equal "Apply" (evaluate "(dcl-Control-GetCaption \"Demo\" \"Tabs\" \"Apply\")")))
    (is (equal '("Strip" "Apply" "Undo")
               (evaluate "(mapcar 'dcl-Control-GetName (dcl-Form-GetControls Demo/Tabs))")))
    (is (eql 1 (evaluate "(dcl-Form-Show Demo/Tabs)")))
    (is (equal '((:form-open 1 "Demo" 2 nil)
                 (:form-open 2 "Demo" 3 nil)
                 (:form-open 3 "Demo" 4 nil)
                 (:property-set 2 2 "Caption" "Do")
                 (:form-show 1))
               (nthcdr 2 (renderer-messages))))
    (opendcl-handle-pending-messages)
    (is (equal '(t nil nil)
               (evaluate "(list seen Demo/Tabs/Apply (dcl-Form-IsActive Demo/Tabs))")))))

(test an-error-in-a-handler-does-not-close-the-form
  (with-opendcl ((:event 1 3 "Clicked" nil) (:form-closed 1 1 nil))
    (let ((said (with-output-to-string (*standard-output*)
                  (is (eql 1 (evaluate "(dcl-Project-Load project)
                                        (defun c:Demo/Main/Ok#OnClicked (/) (car 1))
                                        (defun c:Demo/Main#OnInitialize (/) nil)
                                        (defun c:Demo/Main#OnClose (x y /) nil)
                                        (dcl-Form-Show Demo/Main)"))))))
      (is (search "c:Demo/Main/Ok#OnClicked: error:" said)))))

(test a-renderer-that-is-lost-closes-the-forms
  (with-opendcl ((:event 1 3 "Clicked" nil))
    (evaluate "(dcl-Project-Load project)
               (defun c:Demo/Main/Ok#OnClicked (/) nil)")
    (let ((said (with-output-to-string (*standard-output*)
                  (is (null (evaluate "(dcl-Form-Show Demo/Main)"))))))
      (is (search "it has ended" said)))
    (is (equal '(nil nil)
               (evaluate "(list (dcl-Form-IsActive Demo/Main) Demo/Main/Ok)")))))

(test leaving-a-handler-for-good-closes-the-form
  (with-opendcl ((:event 1 3 "Clicked" nil) (:reply 1 (:ok nil)))
    (evaluate "(dcl-Project-Load project)
               (defun c:Demo/Main/Ok#OnClicked (/) (exit))")
    (is (eq :left (handler-case (evaluate "(dcl-Form-Show Demo/Main)")
                    (serious-condition () :left))))
    (is (null (evaluate "(dcl-Form-IsActive Demo/Main)")))
    (is (equal '(:request 1 :form-close 1 2)
               (first (last (renderer-messages)))))))

(test unloading-a-project-closes-its-forms-only-when-forced
  (with-opendcl ((:reply 1 (:ok nil)))
    (evaluate "(dcl-Project-Load project) (dcl-Form-Show MyTools)")
    (is (null (evaluate "(dcl-Project-Unload \"Demo\")")))
    (is (eq t (evaluate "(dcl-Project-Unload \"Demo\" T)")))
    (is (null (evaluate "(dcl-GetProjects)")))
    (is (equal '((:request 1 :form-close 1 0) (:project-unload "Demo"))
               (last (renderer-messages) 2)))))

(test the-command-opendcl-defines-the-functions
  (clautolisp.autolisp-runtime:reset-default-evaluation-context)
  (clautolisp.autolisp-runtime:without-builtin-layer-hooks
    (clautolisp.autolisp-builtins-core:install-core-builtins)
    (clautolisp.autolisp-runtime:set-runtime-session-host
     (clautolisp.autolisp-runtime:evaluation-context-session
      (clautolisp.autolisp-runtime:default-evaluation-context))
     (clautolisp.cador:make-cador))
    (is (null (evaluate "dcl-Form-Show")))
    (evaluate "(command \"_OPENDCL\")")
    (is (equal '(t t t)
               (evaluate "(mapcar '(lambda (f) (= 'SUBR (type f)))
                            (list dcl-Form-Show dcl_Form_Show
                                  dcl-Control-SetCaption))")))))

(test the-programs-contain-opendcl
  ;; Nothing below the programs depends on it, so their own systems must.
  (is (member "clautolisp/autolisp-opendcl"
              (asdf:system-depends-on
               (asdf:find-system "clautolisp/clautolisp-tool"))
              :test #'equal)))
