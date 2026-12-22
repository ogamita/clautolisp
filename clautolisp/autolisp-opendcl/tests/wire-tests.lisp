;;;; wire-tests.lisp -- the conversation between clautolisp and a renderer.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun lines (&rest messages)
  "A stream of MESSAGES, as the other side would have written them."
  (make-string-input-stream
   (with-output-to-string (out)
     (dolist (message messages)
       (clautolisp.autolisp-dcl:write-sexp-message message out)))))

(defun messages-in (text)
  (with-input-from-string (in text)
    (loop for message = (clautolisp.autolisp-dcl:read-sexp-message in)
          until (eq message :eof)
          collect message)))

(defmacro with-channel ((channel written &rest options) incoming &body body)
  "BODY with CHANNEL reading the list of messages INCOMING; WRITTEN is a function
that gives the messages sent so far."
  (let ((output (gensym)) (sent (gensym)))
    `(let* ((,output (make-string-output-stream))
            (,sent '())
            (,channel (make-wire-channel (apply #'lines ,incoming) ,output
                                         ,@options)))
       (declare (ignorable ,sent))
       (flet ((,written ()
                (setf ,sent
                      (append ,sent
                              (messages-in
                               (get-output-stream-string ,output))))))
         (declare (ignorable #',written))
         ,@body))))

(defun wire-code (function)
  (handler-case (progn (funcall function) nil)
    (opendcl-wire-error (condition) (opendcl-wire-error-code condition))))

(defparameter *runtime-messages*
  '((:opendcl-hello 1)
    (:project-load "Demo" (:project :name "Demo" :forms nil))
    (:project-unload "Demo")
    (:form-show 1 "Demo" "Main" nil)
    (:form-show 2 "Demo" "Main" (10 -20))
    (:form-close 1 2)
    (:property-set 1 0 "Caption" "a \"b\" \\ c")
    (:property-set 1 3 "List" ("a" 1 1.5d0 t nil (-2)))
    (:bye)
    (:request 5 :get-property 1 3 "Caption")
    (:request 6 :call 1 3 "ListBox-AddString" ("x"))
    (:reply 7 (:ok nil))
    (:reply 8 (:error :failed "why"))))

(defparameter *renderer-messages*
  '((:opendcl-hello 1 (:modal :label :text-button))
    (:event 1 3 "Clicked" nil)
    (:event 1 3 "SelChanged" (2 "two"))
    (:form-closed 1 1 (100 200))
    (:form-closed 1 2 nil)
    (:error "no display")
    (:request 1 :event 1 0 "CancelClose" (0))
    (:request 2 :pick :entity ("LINE"))
    (:reply 5 (:ok "OK"))))

(test every-message-crosses-the-wire-unchanged
  (flet ((crosses (side messages)
           (dolist (message messages)
             (let* ((output (make-string-output-stream))
                    (channel (make-wire-channel (lines) output :side side)))
               (wire-send channel message)
               (let ((text (get-output-stream-string output)))
                 (is (equal (list message) (messages-in text)))
                 (is (= 1 (count #\Newline text))))))))
    (crosses :runtime *runtime-messages*)
    (crosses :renderer *renderer-messages*)))

(test a-message-of-the-other-side-or-ill-formed-is-refused
  (with-channel (channel written) '()
    (dolist (message '((:event 1 3 "Clicked" nil)
                       (:form-show 1 "Demo" "Main")
                       (:form-show 1 "Demo" "Main" (1 2 3))
                       (:form-show -1 "Demo" "Main" nil)
                       (:project-load "Demo" ("no"))
                       (:property-set 1 0 "Caption" ("a" . "b"))
                       (:property-set 1 0 "Caption" #(1 2))
                       (:request nil :get-property 1 3 "Caption")
                       (:request 1 :pick :entity nil)
                       (:reply 1 (:maybe 3))
                       (:reply 1 (:error "why"))
                       (:unheard-of) () 12))
      (is (eq :bad-message (wire-code (lambda () (wire-send channel message))))
          "~S" message))
    (is (null (written))))
  (with-channel (channel written) '((:event 1 "3" "Clicked" nil))
    (is (eq :bad-message (wire-code (lambda () (wire-next-message channel)))))))

(test a-request-returns-its-answer
  (with-channel (channel written) '((:reply 1 (:ok "OK")) (:reply 2 (:ok nil)))
    (is (equal "OK" (wire-request channel :get-property 1 3 "Caption")))
    (is (null (wire-request channel :call 1 3 "Tree-Clear" '())))
    (is (equal '((:request 1 :get-property 1 3 "Caption")
                 (:request 2 :call 1 3 "Tree-Clear" nil))
               (written)))))

(test a-refused-request-signals-the-code-of-the-refusal
  (with-channel (channel written) '((:reply 1 (:error :no-such-form "Gone.")))
    (handler-case (progn (wire-request channel :get-property 9 3 "Caption")
                         (is (not "reached")))
      (opendcl-wire-error (condition)
        (is (eq :no-such-form (opendcl-wire-error-code condition)))
        (is (search "Gone." (princ-to-string condition)))))))

(test events-that-come-before-an-answer-are-kept-in-order
  (with-channel (channel written) '((:event 1 3 "KeyDown" ("a" 1 0))
                                    (:event 1 3 "KeyUp" ("a" 1 0))
                                    (:reply 1 (:ok 5))
                                    (:form-closed 1 2 nil))
    (is (eql 5 (wire-request channel :get-property 1 3 "Value")))
    (is (equal '((:event 1 3 "KeyDown" ("a" 1 0)) (:event 1 3 "KeyUp" ("a" 1 0))
                 (:form-closed 1 2 nil))
               (loop repeat 3 collect (wire-next-message channel))))
    (is (eq :eof (wire-next-message channel)))))

(test a-request-of-the-other-side-is-answered-while-waiting
  ;; The renderer asks what CancelClose returns; the handler asks for a property
  ;; before it answers; both conversations end where they should, although the
  ;; answer to the first request comes before the answer to the second.
  (let (channel)
    (with-channel (this written
                        :answer-function
                        (lambda (name &rest arguments)
                          (is (equal '(:event 1 0 "CancelClose" (0))
                                     (cons name arguments)))
                          (equal "yes" (wire-request channel :get-property
                                                     1 4 "Text"))))
        '((:request 1 :event 1 0 "CancelClose" (0))
          (:reply 1 (:ok "first"))
          (:reply 2 (:ok "yes")))
      (setf channel this)
      (is (equal "first" (wire-request channel :get-property 1 3 "Caption")))
      (is (equal '((:request 1 :get-property 1 3 "Caption")
                   (:request 2 :get-property 1 4 "Text")
                   (:reply 1 (:ok t)))
                 (written))))))

(test every-request-gets-an-answer
  (flet ((answer (function)
           (with-channel (channel written :answer-function function)
               '((:request 3 :pick :point nil))
             (catch 'out (wire-next-message channel))
             (first (written)))))
    (is (equal '(:reply 3 (:ok (1.5d0 2.0d0)))
               (answer (lambda (name kind options)
                         (declare (ignore name kind options))
                         (list 1.5d0 2d0)))))
    (is (equal '(:reply 3 (:error :failed "no point"))
               (answer (lambda (&rest arguments)
                         (declare (ignore arguments)) (error "no point")))))
    (is (equal '(:error :bad-value)
               (subseq (third (answer (lambda (&rest arguments)
                                        (declare (ignore arguments)) 1/3)))
                       0 2)))
    (is (equal '(:error :aborted)
               (subseq (third (answer (lambda (&rest arguments)
                                        (declare (ignore arguments))
                                        (throw 'out nil))))
                       0 2)))
    (is (equal '(:error :unsupported) (subseq (third (answer nil)) 0 2)))))

(test an-answer-nobody-waits-for-is-an-error
  (with-channel (channel written) '((:reply 4 (:ok 1)))
    (is (eq :bad-message (wire-code (lambda () (wire-next-message channel)))))))

(test a-renderer-that-ends-is-noticed
  (with-channel (channel written) '((:event 1 3 "Clicked" nil))
    (is (eq :closed (wire-code (lambda ()
                                 (wire-request channel :get-property
                                               1 3 "Text")))))
    (is (equal '(:event 1 3 "Clicked" nil) (wire-next-message channel)))
    (is (eq :eof (wire-next-message channel)))))

(test the-greeting-gives-what-the-renderer-can-show
  (flet ((greet (&rest messages)
           (with-channel (channel written) messages
             (handler-case (wire-greet-renderer channel)
               (opendcl-wire-error (condition)
                 (opendcl-wire-error-code condition))))))
    (is (equal '(:modal :label)
               (greet (list :opendcl-hello *opendcl-protocol-version*
                            '(:modal :label)))))
    (is (eq :version (greet '(:opendcl-hello 99 ()))))
    (is (eq :closed (greet)))
    (is (eq :bad-message (greet '(:error "what?"))))))

(test a-project-crosses-the-wire
  (let* ((project
           (parse (project (append (demo-forms)
                                   (list (form 6 "f" "" -1
                                               (list
                                                (control
                                                 1 1
                                                 (list
                                                  (property 1 2 (wide "Lists"))
                                                  (property 6 3
                                                            (u 8 #xBFB999999999999A))
                                                  (property 6 4 (u 4 1))
                                                  (property 6 11 (u 4 2)
                                                            (wide "a")
                                                            (wide "b"))))))))
                           (list (list (u 4 8) (u 4 100) (u 2 3)
                                       (images 1 8 8 :mask t))))))
         (form (project-to-wire project))
         (output (make-string-output-stream)))
    (wire-send (make-wire-channel (lines) output)
               (list :project-load "Demo" form))
    (let ((message (first (messages-in (get-output-stream-string output)))))
      (is (equal form (third message)))
      (is (equalp project (wire-to-project (third message)))))))

(test base-64-goes-both-ways
  (flet ((encode (text)
           (clautolisp.autolisp-opendcl::octets-to-base64
            (octets (map 'vector #'char-code text))))
         (decode (text)
           (map 'string #'code-char
                (clautolisp.autolisp-opendcl::base64-to-octets text))))
    ;; the examples of RFC 4648
    (loop for (text . code) in '(("" . "") ("f" . "Zg==") ("fo" . "Zm8=")
                                 ("foo" . "Zm9v") ("foob" . "Zm9vYg==")
                                 ("fooba" . "Zm9vYmE=") ("foobar" . "Zm9vYmFy"))
          do (is (equal code (encode text)))
             (is (equal text (decode code))))
    (is (equal "foobar" (decode (format nil "Zm9v~%YmFy"))))
    (is (eq :bad-message (wire-code (lambda () (decode "Zm9*")))))))
