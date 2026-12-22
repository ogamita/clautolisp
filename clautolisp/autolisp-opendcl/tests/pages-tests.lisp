;;;; pages-tests.lisp -- pages of HTML and animations: what the renderer is asked, and
;;;; the same with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun pages-project ()
  "Main has a page, Page, and an animation, Clip."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 24 2 "Page"
                         (event "NavigationComplete" "c:Main/Page#OnNavigated")
                         (event "DocumentComplete" "c:Main/Page#OnComplete")
                         (placed 10 10 100 100))
           (list-control 31 3 "Clip" (placed 120 10 40 40)))))
   '()))

(defun pages-calls (program replies)
  "The value of PROGRAM, where p is the page and c the clip, and what the renderer
was asked, REPLIES being its answers."
  (multiple-value-bind (value sent)
      (value-in-form (format nil "(setq p Demo/Main/Page c Demo/Main/Clip) ~A" program)
                     (loop for reply in replies
                           for number from 1
                           collect `(:reply ,number (:ok ,reply)))
                     (pages-project))
    (values value
            (loop for message in sent
                  when (and (eq (first message) :request)
                            (eq (third message) :call))
                    collect (nthcdr 5 message)))))

(test the-last-events-have-their-numbers
  ;; the other tests take the numbers from the table itself
  (is (equal '("NavigationComplete" "Move" "DocumentComplete" "Timer" "#265")
             (mapcar #'clautolisp.autolisp-opendcl::opendcl-property-name
                     '(146 262 263 264 265)))))

(test pages-ask-the-renderer
  (uiop:with-temporary-file (:pathname file :type "html")
    (let ((name (uiop:native-namestring (truename file))))
      (multiple-value-bind (value calls)
          (pages-calls
           (format nil "(list (dcl-Html-Navigate p ~S)
                  (dcl-Html-Navigate p \"http://example.org/a?b=[c*]\")
                  (dcl-Html-Navigate p \"example.org/a?b=[c*]\")
                  (dcl-Html-Navigate p \"about:blank\")
                  (dcl-Html-GoHome p) (dcl-Html-GoSearch p)
                  (dcl-Html-GetLocationName p)
                  (dcl-Html-SetOffline p) (dcl-Html-SetOffline p nil)
                  (dcl-Html-ReplaceText p \"a\" \"b\")
                  (dcl-Html-UpdateHtmlCode p \"<b>x</b>\")
                  (dcl-Html-GetBusy p))" name)
           '(t t t t t t "Title" t t t t nil))
        (is (equal '(t t t t t t "Title" t t t t nil) value))
        (is (equal `(("Html-Navigate" (,name))
                     ("Html-Navigate" ("http://example.org/a?b=[c*]"))
                     ("Html-Navigate" ("example.org/a?b=[c*]"))
                     ("Html-Navigate" ("about:blank"))
                     ("Html-Navigate" ("about:blank"))
                     ("Html-Navigate" ("about:blank"))
                     ("Html-GetLocationName" nil)
                     ("Html-SetOffline" (t)) ("Html-SetOffline" (nil))
                     ("Html-ReplaceText" ("a" "b"))
                     ("Html-UpdateHtmlCode" ("<b>x</b>"))
                     ("Html-GetBusy" nil))
                   calls))))))

(test animations-ask-the-renderer
  (uiop:with-temporary-file (:pathname file :type "avi")
    (let* ((name (uiop:native-namestring (truename file)))
           (base (subseq name 0 (- (length name) 4))))
      (multiple-value-bind (value calls)
          (pages-calls
           (format nil "(list (dcl-Animation-Load c ~S) (dcl_Animate_Load c ~S)
                  (dcl-Animation-Play c) (dcl-Animation-Play c 1 2 3)
                  (dcl-Animate-Seek c 4) (dcl-Animation-Stop c)
                  (dcl-Animation-Close c))" name base)
           '(t t t t t nil t))
        (is (equal '(t t t t t nil t) value))
        (is (equal `(("Animation-Load" (,name)) ("Animation-Load" (,name))
                     ("Animation-Play" (0 -1 -1)) ("Animation-Play" (1 2 3))
                     ("Animation-Seek" (4)) ("Animation-Stop" nil)
                     ("Animation-Close" nil))
                   calls)))))
  ;; without a name, the file has that of the project
  (multiple-value-bind (value calls)
      (pages-calls "(list (dcl-Animation-Load c) (dcl-Animation-Load c \"none\"))"
                   '(nil nil))
    (is (equal '(nil nil) value))
    (let ((names (mapcar (lambda (call) (first (second call))) calls)))
      (is (every (lambda (name) (uiop:string-suffix-p name ".avi")) names))
      (is (uiop:string-suffix-p (with-slashes (second names)) "/none.avi")))))

(test the-qt-renderer-shows-pages
  (call-with-user
   '()
   (lambda ()
     (is (string=
          ""
          (with-output-to-string (*standard-output*)
            (evaluate
             "(setq trace nil)
              (defun note (x) (setq trace (append trace (list x))))
              (defun c:Main#OnInitialize (/)
                (note (dcl-Html-GoHome Demo/Main/Page))
                (note (dcl-Animation-Load Demo/Main/Clip \"no-such\"))
                (note (dcl-Animation-Play Demo/Main/Clip)))
              (defun c:Main/Page#OnNavigated (url /) (note (list \"at\" url)))
              (defun c:Main/Page#OnComplete (url /)
                (note (list \"all\" url))
                (dcl-Html-UpdateHtmlCode Demo/Main/Page
                  \"<html><head><title>Mine</title></head><body>x <b>y</b></body></html>\")
                (note (dcl-Html-ReplaceText Demo/Main/Page \"x\" \"z\"))
                (note (dcl-Html-GetHtmlDocument Demo/Main/Page))
                (note (dcl-Html-GetLocationName Demo/Main/Page))
                (dcl-Form-Close Demo/Main))
              (dcl-Form-Show Demo/Main)"))))
     (is (equal '(t nil nil ("at" "about:blank") ("all" "about:blank") t "z <b>y</b>"
                  "Mine")
                (evaluate "trace"))))
   (pages-project)))
