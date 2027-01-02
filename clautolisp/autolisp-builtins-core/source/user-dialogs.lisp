;;;; user-dialogs.lisp -- GETFILED, ACAD_COLORDLG and ACAD_TRUECOLORDLG: what the products ask in a dialog is asked at the
;;;; prompt, when there is an input; without one the answer is that of a user who cancels.
;;;;
;;;; Measured by probes/sunset/probe-file-dialogs.lsp and probe-color-dialogs.lsp on AutoCAD 2022 and BricsCAD V25,
;;;; 2027-01-02.

(in-package #:clautolisp.autolisp-builtins-core)

(defun %typed-answer (control &rest arguments)
  "The line that is typed after a prompt, without the blanks around it, or NIL when there is no input."
  (let ((answer (builtin-getstring (autolisp-true) (make-autolisp-string (apply #'format nil control arguments)))))
    (and (typep answer 'autolisp-string) (string-trim '(#\Space #\Tab) (autolisp-string-value answer)))))

(defun %say-to-user (control &rest arguments)
  (builtin-princ (make-autolisp-string (apply #'format nil control arguments))))

;;; --- Files -----------------------------------------------------------------------------------------------------------------

(defun %separator-position (path) (position-if (lambda (c) (find c "/\\")) path :from-end t))

(defun %file-with-type (path types)
  "PATH with the first of TYPES with which there is a file, else with the first type; as it is when it has one."
  (flet ((with (type) (concatenate 'string path "." type)))
    (cond ((or (null types) (filename-extension-present-p path)) path)
          (t (with (or (find-if (lambda (type) (builtin-findfile (make-autolisp-string (with type)))) types) (first types)))))))

(defun %full-file-name (path folder)
  "PATH from FOLDER, a text that ends with a separator, when it has no folder of its own."
  (if (or (%separator-position path) (and (< 1 (length path)) (char= #\: (char path 1))) (string= folder ""))
      path
      (concatenate 'string folder path)))

(defun %chosen-name (path found)
  "The name of the file PATH that is FOUND: PATH when it is a whole one, also through a link to a folder, which FINDFILE follows."
  (if (and (plusp (length path)) (char= #\/ (char path 0))) (make-autolisp-string path) found))

(defun %ask-file (title default types flags)
  "The name of a file, or NIL. FLAGS: 1 a new file, 8 a file of the support path by its name alone (BricsCAD), 32 no question
when the file is there."
  (let* ((cut (%separator-position default)) (folder (subseq default 0 (if cut (1+ cut) 0)))
         (name (subseq default (if cut (1+ cut) 0))) (new (logtest 1 flags)))
    (loop
      (let ((answer (%typed-answer "~%~A~%~:[File to open~;File to save~]~@[ (~{*.~A~^, ~})~]~@[ <~A>~]: "
                                   title new types (and (string/= name "") name))))
        (cond ((or (null answer) (string= answer ".")) (return nil))
              ((and (string= answer "") (string= name "")) (return nil)))
        (let* ((path (%file-with-type (%full-file-name (if (string= answer "") name answer) folder) types))
               (found (builtin-findfile (make-autolisp-string path))) (there (and found (%chosen-name path found))))
          (cond ((not new)
                 (when there (return (if (and (logtest 8 flags) (%bricscad-product-p))
                                         (let* ((full (autolisp-string-value there)) (cut (%separator-position full)))
                                           (%divergence "host-answer" "GETFILED" "the flag 8" "the whole path" "the name of the file alone")
                                           (make-autolisp-string (subseq full (if cut (1+ cut) 0))))
                                         there)))
                 (%say-to-user "~%There is no file ~A.~%" path))
                ((and there (not (logtest 32 flags))
                      (not (member (%typed-answer "~%~A is there already. Replace it? [Yes/No] <No>: " path)
                                   '("y" "yes" "_y" "_yes") :test #'equalp))))
                (there (return there))
                (t
                 ;; a new one: the folder must be there
                 (let* ((cut (%separator-position path)) (place (if cut (subseq path 0 cut) "."))
                        (found (if (string= place "") (make-autolisp-string "") (builtin-findfile (make-autolisp-string place)))))
                   (if found
                       (let ((full (autolisp-string-value found)))
                         (return (%chosen-name path (make-autolisp-string
                                  (format nil "~A~A~A" (string-right-trim "/\\" full) (if (find #\\ full) "\\" "/")
                                          (subseq path (if cut (1+ cut) 0)))))))
                       (%say-to-user "~%There is no folder ~A.~%" place))))))))))

;;; --- Colors ----------------------------------------------------------------------------------------------------------------

(defun %color-words (text layers-p)
  "The color index that TEXT is, or NIL; BYLAYER and BYBLOCK when LAYERS-P."
  (let ((number (and (plusp (length text)) (every #'digit-char-p text) (parse-integer text))))
    (cond ((and number (<= 1 number 255)) number)
          ((not layers-p) nil)
          ((or (eql number 256) (string-equal (string-left-trim "_" text) "bylayer")) 256)
          ((or (eql number 0) (string-equal (string-left-trim "_" text) "byblock")) 0))))

(defun %ask-color (default layers-p convert)
  "What CONVERT makes of the color that is typed, DEFAULT for RETURN; NIL without an input or for a period."
  (loop
    (let ((answer (%typed-answer "~%Color [1 to 255~:[~;, ByLayer, ByBlock~]] <~A>: " layers-p default)))
      (cond ((or (null answer) (string= answer ".")) (return nil))
            ((string= answer "") (return :default))
            ((funcall convert answer) (return (funcall convert answer)))
            (t (%say-to-user "~%That is no color.~%"))))))

(defun %refused-color (operator given)
  "A color that is none: an error on BricsCAD; AutoCAD answers as (princ) does, after a message."
  (%divergence "host-answer" operator (format nil "~A" given) "a message, and no value" "an error")
  (if (%bricscad-product-p)
      (signal-builtin-argument-error :invalid-integer-argument operator "~A expects a color from 0 to 256, got ~S." operator given)
      (%no-argument-printer-value :princ)))

(defun %packed-color-text (packed)
  (format nil "~D,~D,~D" (ldb (byte 8 16) packed) (ldb (byte 8 8) packed) (ldb (byte 8 0) packed)))

(defun %true-color (packed)
  "The groups of a true color: the nearest index, and the color."
  (list (cons 62 (clautolisp.autolisp-runtime:aci-nearest-index (ldb (byte 8 16) packed) (ldb (byte 8 8) packed) (ldb (byte 8 0) packed)))
        (cons 420 packed)))

(defun %typed-true-color (text layers-p)
  "The groups of the color TEXT: an index, or red, green and blue."
  (let ((index (%color-words text layers-p))
        (parts (mapcar (lambda (part) (parse-integer part :junk-allowed t)) (uiop:split-string text :separator ","))))
    (cond (index (list (cons 62 index)))
          ((and (= 3 (length parts)) (every (lambda (part) (and part (<= 0 part 255))) parts))
           (%true-color (logior (ash (first parts) 16) (ash (second parts) 8) (third parts)))))))

(%define-express-functions
 (("GETFILED") (title default types flags)
  (let ((title (%express-text title operator)) (default (%express-text default operator))
        (types (remove "" (uiop:split-string (%express-text types operator) :separator ";") :test #'string=))
        (flags (if (and (floatp flags) (%bricscad-product-p)) (truncate flags) flags)))
    (when (floatp flags)
      (%divergence "real-for-integer" operator "a real for the flags" "an error" "its integer part"))
    (%ask-file title default types (require-int32 flags operator))))
 (("ACAD_COLORDLG") (color &optional (layers-p nil given-p))
  (let* ((layers-p (or (not given-p) layers-p))
         (number (if (and (floatp color) (%bricscad-product-p)) (truncate color) color)))
    (if (or (not (integerp number)) (not (<= 0 number 256))
            (and (not layers-p) (member number '(0 256)) (not (%bricscad-product-p))))
        (%refused-color operator color)
        (let ((answer (%ask-color number layers-p (lambda (text) (%color-words text layers-p)))))
          (if (eq :default answer) number answer)))))
 (("ACAD_TRUECOLORDLG") (color &optional (layers-p nil given-p) by-layer)
  (declare (ignore by-layer))
  (let* ((layers-p (or (not given-p) layers-p))
         (color (if (and (consp color) (consp (first color))) color (list color)))
         (packed (cdr (find-if (lambda (group) (and (consp group) (eql 420 (car group)) (integerp (cdr group)))) color)))
         (index (let ((group (find-if (lambda (group) (or (integerp group) (and (consp group) (eql 62 (car group)) (integerp (cdr group))))) color)))
                  (if (consp group) (cdr group) group))))
    (cond ((not (or packed (and index (<= 0 index 256))))
           (if (%bricscad-product-p) (%refused-color operator color) nil))
          (t (let ((answer (%ask-color (if packed (%packed-color-text packed) index) layers-p
                                       (lambda (text) (%typed-true-color text layers-p)))))
               (cond ((not (eq :default answer)) answer)
                     (packed (%true-color packed))
                     (t (list (cons 62 index))))))))))
