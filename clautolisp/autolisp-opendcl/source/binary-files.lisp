(in-package #:clautolisp.autolisp-opendcl)

;;;; binary-files.lisp -- the files where dcl-BinFile-Write puts AutoLISP values.
;;;;
;;;; A value is its type, a number of ObjectARX in two octets, and what it is made
;;;; of. The end of what a call has written, and that of the file, are types too.

(defparameter *value-types*
  '(:real 5001 :point 5002 :short 5003 :angle 5004 :string 5005 :orientation 5007
    :point-3d 5009 :long 5010 :nothing 5000 :void 5014 :open 5016 :close 5017
    :close-pair 5018 :nil 5019 :code-0 5020 :true 5021
    :end-of-line -6001 :end-of-file -6002))

(defun value-type (number)
  "The name of the type NUMBER, or NIL."
  (loop for (name value) on *value-types* by #'cddr
        when (= value number) return name))

(defstruct bin-file
  (output nil)                          ; the stream of a file to write
  (archive nil)                         ; what is in a file to read
  (damaged nil))

(defun take-bin-file ()
  (need-argument)
  (let* ((argument (first *arguments*))
         (value (and (typep argument 'autolisp-ename) (autolisp-ename-value argument)))
         (file (and (stringp value) (gethash value *handles*))))
    (unless (bin-file-p file) (argument-error "an open binary file is expected"))
    (pop *arguments*)
    file))

;;; Writing

(defun put-type (buffer type)
  (put-number buffer 2 (getf *value-types* type)))

(defun put-autolisp-value (buffer value)
  "VALUE, as it is in a binary file."
  (flet ((put-real (real) (put-number buffer 8 (double-bits real))))
    (cond ((null value) (put-type buffer :nil))
          ((eq value (autolisp-true-symbol)) (put-type buffer :true))
          ((typep value 'autolisp-string)
           (put-type buffer :string)
           (put-text buffer (autolisp-string-value value)))
          ((typep value '(signed-byte 16))
           (put-type buffer :short)
           (put-number buffer 2 value))
          ((typep value '(signed-byte 32))
           (put-type buffer :long)
           (put-number buffer 4 value))
          ((floatp value)
           (put-type buffer :real)
           (put-real value))
          ((and (consp value) (proper-list-p value) (every #'floatp value)
                (<= 2 (length value) 3))
           ;; AutoLISP hands these over as points
           (put-type buffer (if (cddr value) :point-3d :point))
           (mapc #'put-real value))
          ((consp value)
           (put-type buffer :open)
           (loop for rest = value then (cdr rest)
                 while (consp rest)
                 do (put-autolisp-value buffer (car rest))
                 finally (cond (rest (put-autolisp-value buffer rest)
                                     (put-type buffer :close-pair))
                               (t (put-type buffer :close)))))
          (t (argument-error "this is a value that no binary file can hold")))))

(defun write-to-bin-file (file octets)
  "Return false when OCTETS cannot be written."
  (handler-case
      (progn (write-sequence octets (bin-file-output file))
             (finish-output (bin-file-output file))
             t)
    (error (condition)
      (notice "the binary file cannot be written: ~A" condition)
      (setf (bin-file-damaged file) t)
      nil)))

;;; Reading

(defun read-autolisp-values (archive partial)
  "The values up to the end of a line when PARTIAL, else to that of the file. An
error of the project reader when ARCHIVE does not have them."
  ;; a list being read is ((VALUE...) . the ones it is in), the last value first
  (let ((lists (list '())))
    (labels ((add (value) (push value (first lists)))
             (reals (count) (loop repeat count collect (read-double archive)))
             (close-list (pair)
               (when (rest lists)
                 (let ((values (pop lists)))
                   (add (cond ((and pair (rest values))
                               (append (reverse (rest values)) (first values)))
                              ((eq (second values) :dot)
                               (append (reverse (cddr values)) (first values)))
                              (t (reverse (remove :dot values)))))))))
      (loop
        (let ((type (value-type (read-signed archive 2))))
          (case type
            (:end-of-file (unless partial (return)))
            (:end-of-line (when partial (return)))
            ((:nothing :void))
            (:open (push '() lists))
            (:close (close-list nil))
            ;; at the end of the list, or between the two
            (:close-pair (if (rest (first lists))
                             (close-list t)
                             (add :dot)))
            (:nil (add nil))
            (:true (add (autolisp-true-symbol)))
            ((:real :angle :orientation) (add (read-double archive)))
            (:point (add (reals 2)))
            (:point-3d (add (reals 3)))
            (:short (add (read-signed archive 2)))
            (:long (add (read-signed archive 4)))
            ((:string :code-0) (add (make-autolisp-string (read-text archive))))
            (t (project-error :corrupt (archive-position archive)
                              "a value of an unknown type.")))))
      ;; a line can end in the middle of a list
      (loop while (rest lists) do (close-list nil))
      (reverse (remove :dot (first lists))))))

;;; The functions

(define-opendcl-function "BinFile-Open"
  (let* ((name (take-string))
         (mode (string-downcase
                (progn (need-argument)
                       (if (and (string-next-p)
                                (member (autolisp-string-value (first *arguments*))
                                        '("r" "w") :test #'string-equal))
                           (take-string)
                           (argument-error "\"r\" or \"w\" is expected"))))))
    (no-more-arguments)
    (let ((file (if (string= mode "w")
                    (let ((file (write-octets name #())))
                      (and file
                           (make-bin-file
                            :output (open file :direction :output :if-exists :append
                                               :element-type 'octet))))
                    (let ((file (support-file name)))
                      (and file
                           (handler-case
                               (make-bin-file :archive (make-archive (file-octets file)))
                             ((or file-error stream-error) () nil)))))))
      (and file (new-handle file)))))

(define-opendcl-function "BinFile-Write"
  (let ((file (take-bin-file)) (buffer (make-octet-buffer)))
    (when (or (null (bin-file-output file)) (bin-file-damaged file))
      (argument-error "the binary file cannot be written"))
    (loop while *arguments*
          do (put-autolisp-value buffer (first *arguments*))
             (pop *arguments*))
    (put-type buffer :end-of-line)
    (true-value (write-to-bin-file file buffer))))

(define-opendcl-function "BinFile-Read"
  (let* ((file (take-bin-file))
         (archive (bin-file-archive file))
         (partial (progn (need-argument) (take-optional-flag nil))))
    (no-more-arguments)
    (when (or (null archive) (bin-file-damaged file))
      (argument-error "the binary file cannot be read"))
    (handler-case (read-autolisp-values archive partial)
      (opendcl-project-error (condition)
        (cond ((eq (opendcl-project-error-code condition) :truncated)
               ;; there is nothing more
               (setf (archive-position archive) (length (archive-octets archive))))
              (t (setf (bin-file-damaged file) t)))
        nil))))

(define-opendcl-function "BinFile-Check"
  (let* ((file (take-bin-file)) (archive (bin-file-archive file)))
    (no-more-arguments)
    (cond ((bin-file-damaged file) -1)
          ((and archive (>= (archive-position archive) (length (archive-octets archive))))
           1)
          (t 0))))

(define-opendcl-function "BinFile-Close"
  (let* ((handle (first *arguments*)) (file (take-bin-file))
         (output (bin-file-output file)) (buffer (make-octet-buffer 2)))
    (no-more-arguments)
    (remhash (autolisp-ename-value handle) *handles*)
    (put-type buffer :end-of-file)
    (true-value (or (null output)
                    (prog1 (or (bin-file-damaged file) (write-to-bin-file file buffer))
                      (ignore-errors (close output)))))))
