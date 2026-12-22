(in-package #:clautolisp.autolisp-opendcl)

;;;; projects.lisp -- projects in base 64, and the pictures of a project.

(defun take-open-project ()
  "A project and its password, when it has one. NIL when the password is not
given or cannot be checked: the reader only tells that there is one."
  (let* ((project (take-project))
         (password (if (string-next-p) (take-string) ""))
         (known (project-password project)))
    (cond ((and known (string= known password)) project)
          (known nil)
          ((not (getf (rest (project-tree project)) :protected))
           (and (string= password "") project))
          ((string= password "") nil)
          (t (notice "the password of ~A cannot be checked." (project-key project))
             nil))))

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
  ;; as it was loaded: what the program has changed since is not in it
  (let ((project (take-open-project)))
    (no-more-arguments)
    (when project
      (make-autolisp-string (octets-to-base64 (project-octets project))))))

;;; Pictures

(defun find-picture (project id)
  (find id (getf (rest (project-tree project)) :pictures)
        :key (lambda (picture) (getf (rest picture) :id))))

(defun picture-size (picture)
  "The width and height in pixels of PICTURE, or NIL when they are not known."
  (destructuring-bind (&key type data image-list &allow-other-keys) (rest picture)
    (flet ((field (offset)
             (let ((value (loop for i below 4
                                sum (ash (aref data (+ offset i)) (* 8 i)))))
               ;; the height is negative when the first line is that of the top
               (abs (if (logbitp 31 value) (- value (ash 1 32)) value)))))
      (cond (image-list (list (getf (rest image-list) :width)
                              (getf (rest image-list) :height)))
            ((and (eq type :bitmap) (<= 26 (length data)))
             (list (field 18) (field 22)))))))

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
         (picture (and project (find-picture project id)))
         (data (and picture (getf (rest picture) :data))))
    (no-more-arguments)
    (cond (data
           (handler-case
               (with-open-file (out (resolve-open-pathname
                                     (substitute #\/ #\\ name) nil :as-written)
                                    :direction :output :if-exists :supersede
                                    :element-type '(unsigned-byte 8))
                 (write-sequence data out)
                 (autolisp-true-symbol))
             (error (condition)
               (notice "~A cannot be written: ~A" name condition)
               nil)))
          (picture
           (notice "the picture ~D is an icon, which cannot be exported yet." id)
           nil))))
