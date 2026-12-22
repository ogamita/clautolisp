(in-package #:clautolisp.autolisp-opendcl)

;;;; file-dialogs.lisp -- the forms that ask for a file.
;;;;
;;;; Such a form has one file explorer and perhaps controls of the program. The
;;;; renderer gets Start, where to begin, before the form is shown, and sends Files,
;;;; what the user has chosen, before it says that the form is closed.

(defun file-explorer (form)
  "The file explorer of FORM, or NIL."
  (find :file-explorer (rest (form-controls form)) :key #'control-type))

(defun several-files-p (control)
  "Whether the user can choose several files, which is only for a file to open."
  (and (eql (control-value control "FileExplorerStyle") 1)
       (control-value control "MultipleSelection")))

(defun prepare-file-explorer (control)
  "CONTROL is about to be shown."
  (when (and (eq (control-type control) :file-explorer)
             (control-start control))
    (changed-later control "Start")))

(defun take-start ()
  "A folder, a file and an extension, any of the last ones missing: the first two in
one, and the extension."
  (flet ((next () (if (string-next-p) (take-string) "")))
    (let* ((folder (next)) (file (next)) (extension (next)))
      (list (concatenate 'string folder
                         (if (or (string= folder "")
                                 (find (char folder (1- (length folder))) "/\\"))
                             ""
                             "/")
                         file)
            extension))))

(defun show-file-dialog (form)
  "What dcl-Form-Show returns for FORM: the file, or the files in a list, or the
number the form was closed with."
  (let ((explorer (file-explorer form))
        (start (take-start)))
    (no-more-arguments)
    ;; from a handler of its own
    (when (form-number form)
      (return-from show-file-dialog (show-form form nil)))
    (when explorer
      (setf (control-start explorer) start
            (control-chosen explorer) '()))
    (let ((status (show-form form nil)))
      (cond ((not (and explorer (eql status 1))) status)
            ((several-files-p explorer)
             (mapcar #'make-autolisp-string (control-chosen explorer)))
            (t (make-autolisp-string (or (first (control-chosen explorer)) "")))))))

(macrolet ((define-simple (&rest names)
             `(progn ,@(loop for name in names
                             collect `(define-asking-function :file-explorer ,name
                                        '())))))
  (define-simple "GetFileExt" "GetFileName" "GetFileNameList" "GetFileTitle"
                 "GetFolderName" "GetFolderPath" "GetPathName" "GetSelCount"))

(define-asking-function :file-explorer "SetOkButtonText" (list (take-string)))
