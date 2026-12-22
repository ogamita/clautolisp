(in-package #:clautolisp.autolisp-opendcl)

;;;; pages.lisp -- pages of HTML, and animations.
;;;;
;;;; What they show is the renderer's own: the user goes from a page to another, and
;;;; a page comes from the network. The functions therefore all ask the renderer.

;;; Pages

(defun page-name (name)
  "NAME, or the full name of the file that it is."
  (or (and (not (search "://" name))
           (not (eql (search "about:" name :test #'char-equal) 0))
           ;; what follows the name of a site is no name of a file for Lisp
           (handler-case (support-file name)
             (error () nil)))
      name))

(define-asking-function :html "Navigate" (list (page-name (take-string))))
(define-asking-function :html "UpdateHtmlCode" (list (take-string)))
(define-asking-function :html "ReplaceText"
  (let ((old (take-string)))
    (list old (take-string))))
(define-asking-function :html "SetOffline" (list (take-optional-flag t)))

(macrolet ((define-simple (&rest names)
             `(progn ,@(loop for name in names
                             collect `(define-asking-function :html ,name '())))))
  (define-simple "GetBusy" "GetFullName" "GetHtmlDocument" "GetLocationName"
                 "GetLocationURL" "GetOffline" "GoBack" "GoForward" "Refresh"
                 "Stop"))

;; There is neither a home page nor one to search from here: an empty one.
(macrolet ((define-empty (name)
             `(define-list-function (control :html) ,name
                (no-more-arguments)
                (ask-renderer control "Html-Navigate" '("about:blank")))))
  (define-empty "GoHome")
  (define-empty "GoSearch"))

;;; Animations

(defun animation-file (control name)
  "The full name of the .avi file NAME, looked for as LOAD does, then beside the
project; what it would be there if there is none."
  (let* ((project (form-project (control-form control)))
         (file (and (project-source-file project)
                    (uiop:native-namestring
                     (uiop:pathname-directory-pathname
                      (project-source-file project)))))
         (name (if (and (<= 4 (length name))
                        (string-equal ".avi" name :start2 (- (length name) 4)))
                   name
                   (concatenate 'string name ".avi"))))
    (or (support-file name)
        (concatenate 'string file (substitute #\/ #\\ name)))))

(define-list-function (control :animation) "Load"
  (let ((name (if *arguments*
                  (take-string)
                  ;; that of the project
                  (let ((file (project-source-file
                               (form-project (control-form control)))))
                    (if file
                        (subseq (file-namestring file)
                                0 (position #\. (file-namestring file)))
                        (project-key (form-project (control-form control))))))))
    (no-more-arguments)
    (ask-renderer control "Animation-Load" (list (animation-file control name)))))

(define-asking-function :animation "Play"
  (let* ((first (take-optional-integer 0))
         (last (take-optional-integer -1)))
    (list first last (take-optional-integer -1))))

(define-asking-function :animation "Seek" (list (take-integer)))
(define-asking-function :animation "Stop" '())
(define-asking-function :animation "Close" '())
