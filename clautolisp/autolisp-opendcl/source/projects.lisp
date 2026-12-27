(in-package #:clautolisp.autolisp-opendcl)

;;;; projects.lisp -- projects in base 64, and the pictures of a project.

(defun password-of-project (project)
  "The one dcl-Project-Import gave it, or that of its file."
  (or (project-password project)
      (let ((archive (make-archive (unpack-project (project-octets project)))))
        (read-unsigned archive 1)       ; version
        (read-text archive))))

(defun take-open-project ()
  "A project and its password, when it has one. NIL when this one is wrong."
  (let ((project (take-project))
        (password (if (string-next-p) (take-string) "")))
    (and (string= password (password-of-project project)) project)))

(define-opendcl-function "Project-GetForms"
  (let ((project (take-open-project)))
    (no-more-arguments)
    (when project
      (loop for form in (project-forms project)
            collect (control-handle (form-itself form))))))

(define-opendcl-function "Project-Import"
  (need-argument)
  (let* ((text (if (listp (first *arguments*))
                   (loop for part in (pop *arguments*)
                         unless (typep part 'autolisp-string)
                           do (argument-error "a list of strings is expected")
                         collect (autolisp-string-value part) into parts
                         finally (return (apply #'concatenate 'string parts)))
                   (take-string)))
         (password (and (string-next-p) (text-or-nil (take-string))))
         (key (and (string-next-p) (text-or-nil (take-string)))))
    (no-more-arguments)
    (handler-case
        (let* ((octets (project-text-octets text))
               (tree (parse-opendcl-project octets))
               (key (or key (text-or-nil (getf (rest tree) :name))
                        (unused-project-key)))
               (loaded (find-project key)))
          (when (getf (rest tree) :forms)
            (when loaded (unload-project loaded t))
            (let ((project (add-project tree octets key)))
              (setf (project-password project) password)
              (make-autolisp-string key))))
      (opendcl-project-error (condition)
        (notice "~A" condition)
        nil))))

(defun unused-project-key ()
  (loop for i from 1
        for key = (format nil "Project~D" i)
        unless (find-project key)
          return key))

(define-opendcl-function "Project-Export"
  (let ((project (take-open-project)))
    (no-more-arguments)
    (when project
      (make-autolisp-string (base64-lines (present-project-octets project))))))

(defun write-octets (name octets)
  "Write the file that the program calls NAME. Return its pathname, or NIL when it
cannot be written."
  (handler-case
      (let ((file (resolve-open-pathname (substitute #\/ #\\ name) nil :as-written)))
        ;; CCL makes the folders that are missing
        (unless (uiop:directory-exists-p (uiop:pathname-directory-pathname file))
          (return-from write-octets nil))
        (with-open-file (out file :direction :output :if-exists :supersede
                                  :element-type 'octet)
          (write-sequence octets out))
        file)
    (error (condition)
      (notice "~A cannot be written: ~A" name condition)
      nil)))

(define-opendcl-function "Project-SaveAs"
  ;; the password comes after the name
  (let* ((project (take-project))
         (name (take-string))
         (password (if (string-next-p) (take-string) "")))
    (no-more-arguments)
    (when (string= password (password-of-project project))
      (let* ((octets (present-project-octets project))
             (lispp (uiop:string-suffix-p (string-downcase name) ".lsp"))
             (file (write-octets
                    name
                    (if lispp
                        (map 'octets #'char-code
                             (let ((line (format nil "\"~C~C\"" #\Return #\Newline)))
                               (format nil "'(\"~A\")" (base64-lines octets line))))
                        octets))))
        (when file
          (unless lispp (setf (project-source-file project) (truename file)))
          (autolisp-true-symbol))))))

;;; Pictures

(defun find-picture (project id)
  (find id (getf (rest (project-tree project)) :pictures)
        :key (lambda (picture) (getf (rest picture) :id))))

(defun picture-size (picture)
  "The width and height in pixels of PICTURE, or NIL when they are not known."
  (destructuring-bind (&key data image-list &allow-other-keys) (rest picture)
    (cond (image-list (list (getf (rest image-list) :width)
                            (getf (rest image-list) :height)))
          (data (image-size data)))))

(define-opendcl-function "Project-GetPictures"
  (let ((project (take-open-project)))
    (no-more-arguments)
    (when project
      (sort (loop for picture in (getf (rest (project-tree project)) :pictures)
                  collect (getf (rest picture) :id))
            #'<))))

(define-opendcl-function "Project-GetPictureSize"
  (let* ((project (take-open-project))
         (id (take-integer))
         (picture (and project (find-picture project id))))
    (no-more-arguments)
    (and picture (picture-size picture))))

(define-opendcl-function "Project-ExportPicture"
  (let* ((project (take-open-project))
         (id (take-integer))
         (name (take-string))
         (picture (and project (find-picture project id))))
    (no-more-arguments)
    (when picture
      (destructuring-bind (&key data image-list &allow-other-keys) (rest picture)
        (handler-case
            (when (write-octets name (or data
                                         (and image-list (icon-file image-list))
                                         (image-error "it is empty.")))
              (autolisp-true-symbol))
          (image-file-error (condition)
            (notice "the picture ~D cannot be exported: ~A" id condition)
            nil))))))

(defun set-picture (project id picture)
  "Make PICTURE, or none when it is NIL, the picture ID of PROJECT. The forms on the
screen show it."
  (let ((tree (project-tree project)) (shows '()))
    (map-values (lambda (control start end name type)
                  (declare (ignore start end))
                  (when (and (eql type 7) (eql id (control-value control name)))
                    (push (cons control name) shows)))
                (project-places (unpack-project (project-octets project))) project)
    (setf (getf (rest tree) :pictures)
          (append (remove id (getf (rest tree) :pictures)
                          :key (lambda (other) (getf (rest other) :id)))
                  (and picture (list picture))))
    (pushnew id (project-new-pictures project))
    (when (and *channel* (member project *renderer-projects*))
      (wire-send *channel* (list :picture-set (project-key project) id
                                 (and picture (project-to-wire picture)))))
    (loop for (control . name) in shows
          do (unless picture (note-value control name -1))
             (when (form-number (control-form control))
               (send-property control name)))))

(define-opendcl-function "Project-SetPicture"
  (let* ((project (take-open-project))
         (id (take-integer))
         (name (progn (need-argument)
                      (if (first *arguments*) (take-string) (pop *arguments*)))))
    (no-more-arguments)
    (cond ((null project) nil)
          ((null name)
           (when (find-picture project id) (set-picture project id nil))
           (autolisp-true-symbol))
          (t
           (handler-case
               (progn
                 (set-picture project id
                              (picture-of-file
                               id (file-octets
                                   (resolve-open-pathname (substitute #\/ #\\ name)
                                                          nil))))
                 (autolisp-true-symbol))
             ;; OpenDCL returns T here too, and the picture is lost
             ((or image-file-error file-error stream-error) (condition)
               (notice "the picture ~D cannot be ~A: ~A" id name condition)
               nil))))))

;;; What a project is made of

(define-opendcl-function "Project-Dump"
  (let* ((project (take-project))
         (deep (take-optional-flag nil))
         (tree (rest (project-tree project))))
    (no-more-arguments)
    (format *standard-output*
            "~&~A: Project, version ~D of the format, ~D form~:P, ~D picture~:P~%"
            (project-key project) (getf tree :version)
            (length (project-forms project)) (length (getf tree :pictures)))
    (when deep
      (dolist (form (project-forms project))
        (dolist (control (form-controls form))
          (describe-control control t))))
    (autolisp-true-symbol)))
