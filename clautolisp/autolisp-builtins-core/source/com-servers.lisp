(in-package #:clautolisp.autolisp-builtins-core)

;;;; The helper ActiveX servers of Windows scripting (activex-emulation-3): WScript.Shell,
;;;; Scripting.Dictionary and Scripting.FileSystemObject, on every system and for every host.
;;;; What they answer to Lisp was measured 2026-12-23 in AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; on Windows (probes/sunset/probe-activex-step3b.lsp). BricsCAD V26 on macOS has none:
;;;; vlax-create-object is nil there (probe-activex-step3a.lsp), and so it is here under a
;;;; macOS dialect.
;;;;
;;;; An object is a VLA-object whose value is a COM-SERVER-OBJECT. %VLA-HOST (api.lisp) gives
;;;; the vlax functions *COM-SERVER-HOST* for it, in the place of the CAD's host.

(defmethod print-object ((object com-server-object) stream)
  (format stream "~A" (com-server-object-interface object)))

(defun com-server-object-interface (object)
  (or (second (assoc (com-server-object-class object)
                     '((:dictionary "IDictionary") (:shell "IWshShell3")
                       (:environment "IWshEnvironment") (:folders "IWshCollection")
                       (:exec "IWshExec") (:fso "IFileSystem3") (:stream "ITextStream")
                       (:file "IFile") (:folder "IFolder") (:drive "IDrive")
                       (:files "IFileCollection") (:subfolders "IFolderCollection")
                       (:drives "IDriveCollection"))))
      "IDispatch"))

(defun %com-server-error (control &rest arguments)
  (apply #'clautolisp.autolisp-runtime:signal-autolisp-runtime-error :automation-error
         (concatenate 'string "Automation Error. " control) arguments))

(defstruct text-stream stream (direction :input) (line 1) (column 1) (newline (string #\Newline)))

;;; --- Members ----------------------------------------------------------------------------------

(defvar *com-server-members* (make-hash-table :test #'equalp)
  "(CLASS . NAME) -> (KIND FEWEST MOST GETTER PUTTER); KIND is :METHOD, whose function is the
GETTER, or :PROPERTY, whose arguments are its index.")

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun %argument-counts (lambda-list)
    (let ((optional (member '&optional lambda-list)))
      (list (length (ldiff lambda-list optional))
            (+ (length (ldiff lambda-list optional)) (max 0 (1- (length optional))))))))

(defmacro define-com-method (class name lambda-list &body body)
  "The method NAME of the objects of CLASS. DATA is what the object holds; the arguments are
strings and numbers of Common Lisp."
  `(setf (gethash (cons ,class ,name) *com-server-members*)
         (list :method ,@(%argument-counts lambda-list)
               (lambda (data ,@lambda-list) (declare (ignorable data)) ,@body)
               nil)))

(defmacro define-com-property (class name index &key get put)
  "The property NAME, with the arguments INDEX; VALUE is the new one in PUT."
  `(setf (gethash (cons ,class ,name) *com-server-members*)
         (list :property ,@(%argument-counts index)
               (lambda (data ,@index)
                 (declare (ignorable data ,@(remove '&optional index)))
                 ,get)
               ,(and put `(lambda (data value ,@index) (declare (ignorable data)) ,put)))))

(defun %com-server-member (object name)
  (gethash (cons (com-server-object-class object) name) *com-server-members*))

(defun %com-server-of (vla)
  "The server object VLA is, still alive, or an error."
  (let ((object (autolisp-vla-object-value vla)))
    (when (com-server-object-released-p object)
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :released-vla-object "The VLA-OBJECT was released."))
    object))

(defun %com-server-argument (value)
  "VALUE as the methods take it: out of its VARIANT, a string as one of Common Lisp."
  (cond ((typep value 'autolisp-string) (autolisp-string-value value))
        ((typep value 'autolisp-variant)
         (let ((content (autolisp-variant-value value)))
           (%com-server-argument (if (consp content) (cdr content) content))))
        (t value)))

(defun %com-server-true-p (value)
  (or (and (integerp value) (/= 0 value))
      (and (typep value 'autolisp-symbol)
           (member (autolisp-symbol-name value) '(":VLAX-TRUE" "T") :test #'string-equal)
           t)))

(defun %com-server-boolean (value) (if value :true :false))

(defun %com-server-object (class data)
  (make-autolisp-vla-object :value (make-com-server-object :class class :data data)))

(defun %com-server-result (value)
  (case value
    (:true (clautolisp.autolisp-runtime:intern-autolisp-symbol ":VLAX-TRUE"))
    (:false (clautolisp.autolisp-runtime:intern-autolisp-symbol ":VLAX-FALSE"))
    (t (if (stringp value) (make-autolisp-string value) value))))

(defun %com-server-call (name fewest most function first arguments)
  (unless (<= fewest (length arguments) most)
    (%com-server-error "Wrong number of arguments for ~A" name))
  (handler-case
      (%com-server-result
       (apply function (append first (mapcar #'%com-server-argument arguments))))
    (autolisp-runtime-error (condition) (error condition))
    (error (condition)
      (%com-server-error "~A: ~A" name (remove #\Newline (princ-to-string condition))))))

(defun com-server-get (vla name &rest index)
  (let* ((object (%com-server-of vla)) (member (%com-server-member object name)))
    (unless (eq :property (first member))
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :unknown-com-property "~A has no property named ~A." object name))
    (destructuring-bind (fewest most getter putter) (rest member)
      (declare (ignore putter))
      (%com-server-call name fewest most getter (list (com-server-object-data object)) index))))

(defun com-server-put (vla name arguments)
  "Set the property NAME; ARGUMENTS are its index, then the value."
  (let* ((object (%com-server-of vla)) (member (%com-server-member object name)))
    (unless (eq :property (first member))
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :unknown-com-property "~A has no property named ~A." object name))
    (destructuring-bind (fewest most getter putter) (rest member)
      (declare (ignore getter))
      (unless putter
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :com-read-only-property "The property ~A is read-only." name))
      (%com-server-call name fewest most
                        (lambda (data &rest index)
                          (apply putter data (%com-server-argument (car (last arguments))) index))
                        (list (com-server-object-data object))
                        (butlast arguments))
      nil)))

(defclass com-server-host (clautolisp.autolisp-host:host) ()
  (:documentation "What the vlax functions call for the objects of this file."))

(defvar *com-server-host* (make-instance 'com-server-host :name "com-servers"))

(defmethod host-vlax-get-property ((host com-server-host) vla name) (com-server-get vla name))
(defmethod host-vlax-put-property ((host com-server-host) vla name value)
  (com-server-put vla name (list value)))

(defmethod host-vlax-invoke-method ((host com-server-host) vla name args)
  (let* ((object (%com-server-of vla)) (member (%com-server-member object name)))
    ;; a property is no method, not even one with an index (measured)
    (unless (eq :method (first member))
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :unknown-com-method "~A has no method named ~A." object name))
    (destructuring-bind (fewest most function putter) (rest member)
      (declare (ignore putter))
      (%com-server-call name fewest most function (list (com-server-object-data object)) args))))

(defmethod host-vlax-property-available-p ((host com-server-host) vla name)
  (eq :property (first (%com-server-member (%com-server-of vla) name))))

(defmethod host-vlax-property-read-only-p ((host com-server-host) vla name)
  (null (fifth (%com-server-member (%com-server-of vla) name))))

(defmethod host-vlax-method-applicable-p ((host com-server-host) vla name)
  (eq :method (first (%com-server-member (%com-server-of vla) name))))

(defmethod host-vlax-release-object ((host com-server-host) vla)
  (let ((object (%com-server-of vla)))
    (when (and (eq :stream (com-server-object-class object))
               (text-stream-p (com-server-object-data object)))
      (%close-text-stream (com-server-object-data object)))
    (setf (com-server-object-released-p object) t)
    0))

(defmethod host-vlax-describe-object ((host com-server-host) vla)
  (let ((class (com-server-object-class (%com-server-of vla))) (properties '()) (methods '()))
    (maphash (lambda (key member)
               (when (eq class (car key))
                 (if (eq :method (first member))
                     (push (cdr key) methods)
                     (push (list (cdr key)) properties))))
             *com-server-members*)
    (values (sort properties #'string-lessp :key #'first) (sort methods #'string-lessp))))

(defmethod host-vlax-collection-items ((host com-server-host) vla)
  (let* ((object (%com-server-of vla)) (data (com-server-object-data object)))
    (ecase (com-server-object-class object)
      (:files (mapcar #'%file-object (%folder-files data)))
      (:subfolders (mapcar #'%folder-object (%folder-folders data)))
      (:drives (mapcar (lambda (letter) (%com-server-object :drive letter)) (%drive-letters)))
      (:environment (mapcar #'make-autolisp-string (%environment-strings)))
      ;; AutoCAD: an error; BricsCAD: as if it was empty
      ((:dictionary :folders :shell :exec :fso :stream :file :folder :drive)
       (%divergence "host-answer" "VLAX-MAP-COLLECTION" "a helper object that is no collection"
                    "an error" "nothing, as for an empty collection")
       (if (%bricscad-product-p)
           '()
           (%com-server-error "~A is not a collection" object))))))

;;; --- Scripting.Dictionary ---------------------------------------------------------------------

(defstruct (scripting-dictionary (:conc-name dictionary-))
  (entries (make-hash-table :test #'equal)) (compare-mode 0) (counter 0))

(defun %dictionary-key (dictionary key)
  "What the entry of KEY is found by."
  (cond ((and (stringp key) (/= 0 (dictionary-compare-mode dictionary))) (string-downcase key))
        ;; 1 and 1.0 are one key
        ((realp key) (rational key))
        ((typep key 'autolisp-vla-object) (autolisp-vla-object-value key))
        (t key)))

(defun %dictionary-entry (dictionary key)
  "The (ORDER KEY VALUE) of KEY, or NIL."
  (gethash (%dictionary-key dictionary key) (dictionary-entries dictionary)))

(defun %dictionary-add (dictionary key value)
  (setf (gethash (%dictionary-key dictionary key) (dictionary-entries dictionary))
        (list (incf (dictionary-counter dictionary)) key value)))

(defun %dictionary-in-order (dictionary)
  (sort (loop for entry being the hash-values of (dictionary-entries dictionary) collect entry)
        #'< :key #'first))

(defun %com-server-variant (value)
  "VALUE in a VARIANT. A small integer is a short one on BricsCAD."
  (make-autolisp-variant
   :value (cond ((null value) (cons :empty nil))
                ((stringp value) (cons :string (make-autolisp-string value)))
                ((integerp value)
                 (when (<= -32768 value 32767)
                   (%divergence "host-answer" "VLAX-GET-PROPERTY" "a small integer of a dictionary"
                                "a VARIANT of type 3" "a VARIANT of type 2"))
                 (cons (if (and (%bricscad-product-p) (<= -32768 value 32767)) :short :integer)
                       value))
                ((realp value) (cons :real value))
                ((typep value 'autolisp-vla-object) (cons :object value))
                ((typep value 'autolisp-safearray) (cons :array value))
                (t (cons :variant value)))))

(defun %com-server-variants (values)
  "The array of the VARIANTs of VALUES, in a VARIANT."
  (%safearray-variant
   (make-autolisp-safearray
    :value (make-safearray-data :type-tag :variant
                                :bounds (list (list 0 (1- (length values))))
                                :storage (map 'vector #'%com-server-variant values)))))

(define-com-property :dictionary "Count" () :get (hash-table-count (dictionary-entries data)))

(define-com-property :dictionary "CompareMode" ()
  ;; measured: BricsCAD gives it in a VARIANT
  :get (if (progn (%divergence "host-answer" "VLAX-GET-PROPERTY" "the CompareMode of a dictionary"
                               "an integer" "a VARIANT")
                  (%bricscad-product-p))
           (make-autolisp-variant :value (cons :integer (dictionary-compare-mode data)))
           (dictionary-compare-mode data))
  :put (if (and (integerp value) (zerop (hash-table-count (dictionary-entries data))))
           (setf (dictionary-compare-mode data) value)
           (%com-server-error "CompareMode: the dictionary is not empty")))

(define-com-property :dictionary "Item" (key)
  ;; a key that is not there is added
  :get (%com-server-variant
        (third (or (%dictionary-entry data key) (%dictionary-add data key nil))))
  :put (let ((entry (%dictionary-entry data key)))
         (if entry (setf (third entry) value) (%dictionary-add data key value))))

(define-com-property :dictionary "Key" (key)
  :get (%com-server-error "Key can only be set")
  :put (let ((entry (%dictionary-entry data key)))
         (cond ((null entry) (%com-server-error "There is no key ~S" key))
               ((let ((other (%dictionary-entry data value))) (and other (not (eq other entry))))
                (%com-server-error "The key ~S is there already" value))
               (t (remhash (%dictionary-key data key) (dictionary-entries data))
                  (setf (second entry) value
                        (gethash (%dictionary-key data value) (dictionary-entries data)) entry)))))

(define-com-method :dictionary "Add" (key value)
  (when (%dictionary-entry data key) (%com-server-error "The key ~S is there already" key))
  (%dictionary-add data key value)
  nil)

(define-com-method :dictionary "Exists" (key) (%com-server-boolean (%dictionary-entry data key)))
(define-com-method :dictionary "Keys" ()
  (%com-server-variants (mapcar #'second (%dictionary-in-order data))))
(define-com-method :dictionary "Items" ()
  (%com-server-variants (mapcar #'third (%dictionary-in-order data))))

(define-com-method :dictionary "Remove" (key)
  (unless (remhash (%dictionary-key data key) (dictionary-entries data))
    (%com-server-error "There is no key ~S" key))
  nil)

(define-com-method :dictionary "RemoveAll" () (clrhash (dictionary-entries data)) nil)

;;; --- TextStream ----------------------------------------------------------------------------------

(defun %close-text-stream (text)
  (when (text-stream-stream text)
    (close (text-stream-stream text))
    (setf (text-stream-stream text) nil)))

(defun %text-stream-of (text direction)
  "The stream of TEXT, open for DIRECTION."
  (unless (and (text-stream-stream text) (eq direction (text-stream-direction text)))
    (%com-server-error "Bad file mode"))
  (text-stream-stream text))

(defun %text-advance (text character)
  (cond ((char= character #\Newline)
         (incf (text-stream-line text)) (setf (text-stream-column text) 1))
        (t (incf (text-stream-column text)))))

(defun %text-end-p (text) (null (peek-char nil (%text-stream-of text :input) nil nil)))

(defun %text-read (text &key count line)
  "What is next in TEXT: COUNT characters, or a LINE without its end, or all."
  (when (%text-end-p text) (%com-server-error "Input past end of file"))
  (let* ((stream (%text-stream-of text :input))
         (result (with-output-to-string (out)
                   (loop for n from 0
                         for character = (and (or (null count) (< n count))
                                              (read-char stream nil nil))
                         while character
                         do (%text-advance text character)
                            (when (and line (char= character #\Newline)) (return))
                            (write-char character out)))))
    (if line (string-right-trim '(#\Return) result) result)))

(defun %text-write (text string)
  (let ((stream (%text-stream-of text :output)))
    (write-string string stream)
    (loop for character across string do (%text-advance text character)))
  nil)

(define-com-property :stream "Line" () :get (text-stream-line data))
(define-com-property :stream "Column" () :get (text-stream-column data))
(define-com-property :stream "AtEndOfStream" () :get (%com-server-boolean (%text-end-p data)))

(define-com-property :stream "AtEndOfLine" ()
  :get (%com-server-boolean (member (peek-char nil (%text-stream-of data :input) nil #\Newline)
                                    '(#\Newline #\Return))))

(define-com-method :stream "Read" (count) (%text-read data :count count))
(define-com-method :stream "ReadLine" () (%text-read data :line t))
(define-com-method :stream "ReadAll" () (if (%text-end-p data) "" (%text-read data)))
(define-com-method :stream "Skip" (count) (%text-read data :count count) nil)
(define-com-method :stream "SkipLine" () (%text-read data :line t) nil)
(define-com-method :stream "Write" (text) (%text-write data (%server-text text)))

(define-com-method :stream "WriteLine" (&optional (text ""))
  (%text-write data (concatenate 'string (%server-text text) (text-stream-newline data))))

(define-com-method :stream "WriteBlankLines" (count)
  (loop repeat count do (%text-write data (text-stream-newline data))))

(define-com-method :stream "Close" () (%close-text-stream data) nil)

(defun %server-text (value) (if (stringp value) value (princ-to-string value)))

(defun %server-external-format (unicode direction)
  "The encoding of a text file: UTF-16, or the ANSI one, which is that of OPEN here but under
a product's Windows dialect."
  (clautolisp.autolisp-reader.internal:external-format-without-newline
   (cond (unicode (parse-open-external-format "UTF-16LE"))
         ((and (%vendor-product) (%dialect-windows-p (current-evaluation-dialect)))
          (parse-open-external-format "windows-1252"))
         (t (open-default-external-format direction)))))

(defun %open-text-stream (pathname mode unicode &key (create t))
  "The TextStream object of the file PATHNAME: MODE is 1 to read, 2 to write, 8 to append."
  (let ((there (uiop:file-exists-p pathname)))
    (unless (member mode '(1 2 8)) (%com-server-error "Invalid file mode ~S" mode))
    (unless (or there (and create (/= mode 1))) (%com-server-error "File not found"))
    (let* ((direction (if (eql mode 1) :input :output))
           (stream (clautolisp.autolisp-reader:open-with-external-format
                    pathname :direction direction
                             :if-exists (if (eql mode 8) :append :supersede)
                             :if-does-not-exist (if (eql mode 1) :error :create)
                             :external-format (%server-external-format unicode direction))))
      (when unicode
        (cond ((and (eq direction :input) (eql (peek-char nil stream nil nil) (code-char #xFEFF)))
               (read-char stream))
              ((and (eq direction :output) (not (and there (eql mode 8))))
               (write-char (code-char #xFEFF) stream))))
      (%com-server-object
       :stream (make-text-stream :stream stream :direction direction
                                 :newline (if (eq :lf (default-line-ending))
                                              (string #\Newline)
                                              (coerce '(#\Return #\Newline) 'string)))))))

;;; --- Paths -------------------------------------------------------------------------------------------

(defun %windows-path-p (path)
  (or (find #\\ path) (and (<= 2 (length path)) (char= #\: (char path 1)))))

(defun %split-server-path (path)
  "(values DRIVE REST) of PATH: \"C:\", the \\\\server\\share, or \"\"."
  (let ((path (string-right-trim " " path)))
    (flet ((separator (from)
             (position-if (lambda (c) (find c "/\\")) path :start (min from (length path)))))
      (cond ((and (<= 2 (length path)) (char= #\: (char path 1)))
             (values (subseq path 0 2) (subseq path 2)))
            ((and (< 2 (length path)) (string= "\\\\" path :end2 2) (separator 2))
             (let ((end (or (separator (1+ (separator 2))) (length path))))
               (values (subseq path 0 end) (subseq path end))))
            (t (values "" path))))))

(defun %server-path-leaf (path)
  "(values LEAF PARENT) of PATH."
  (multiple-value-bind (drive rest) (%split-server-path path)
    (let* ((root (and (plusp (length rest)) (find (char rest 0) "/\\") (string (char rest 0))))
           (rest (string-right-trim "/\\" rest))
           (at (position-if (lambda (c) (find c "/\\")) rest :from-end t))
           (leaf (if at (subseq rest (1+ at)) rest))
           (parent (cond ((null at) "")
                         ((and root (zerop at)) root)
                         (t (subseq rest 0 at)))))
      (cond
        ((string= "" leaf) (values "" ""))
        ;; \\server\share has no \ after it; C:\ has
        ((and root (string= parent root) (< 2 (length drive))) (values leaf drive))
        (t (values leaf (concatenate 'string drive parent)))))))

(defun %server-path-extension (path)
  (let* ((leaf (%server-path-leaf path)) (dot (position #\. leaf :from-end t)))
    (if dot (subseq leaf (1+ dot)) "")))

(defun %server-path-base (path)
  (let* ((leaf (%server-path-leaf path)) (dot (position #\. leaf :from-end t)))
    (if dot (subseq leaf 0 dot) leaf)))

(defun %join-server-path (path name)
  (cond ((string= "" path) name)
        ((string= "" name) path)
        (t (format nil "~A~A~A" (string-right-trim "/\\" path)
                   (if (or (%windows-path-p path) (uiop:os-windows-p)) "\\" "/")
                   (string-left-trim "/\\" name)))))

(defun %absolute-server-path (path)
  "PATH from its root, without . and .."
  (let ((path (if (or (find-if (lambda (c) (find c "/\\")) path :end (min 1 (length path)))
                      (string/= "" (%split-server-path path)))
                  path
                  (concatenate 'string (string-right-trim "/\\" (%server-current-directory))
                               "/" path))))
    (multiple-value-bind (drive rest) (%split-server-path path)
      (let ((separator (if (or (%windows-path-p path) (uiop:os-windows-p)) #\\ #\/)) (parts '()))
        (dolist (part (uiop:split-string rest :separator "/\\"))
          (cond ((member part '("" ".") :test #'string=))
                ((string= part "..") (pop parts))
                (t (push part parts))))
        (format nil "~A~C~{~A~}" drive separator
                (loop for (part . more) on (reverse parts)
                      collect part when more collect (string separator)))))))

(defun %server-pathname (path &optional (leaf :must-exist))
  "The pathname of the file PATH of a program."
  (resolve-open-pathname (string-right-trim "/\\" path) "FileSystemObject" leaf))

(defun %server-directory (path &optional (leaf :must-exist))
  (resolve-open-pathname (ensure-directory-string path) "FileSystemObject" leaf))

(defun %server-path-string (pathname)
  "The name a program has for PATHNAME."
  (let* ((string (%map-out-safe (uiop:native-namestring pathname)))
         (string (if (< 1 (length string)) (string-right-trim "/\\" string) string)))
    (cond ((and (= 2 (length string)) (char= #\: (char string 1)))
           (concatenate 'string string "\\"))
          ((%windows-path-p string) (substitute #\\ #\/ string))
          (t string))))

(defun %server-current-directory ()
  (%server-path-string (uiop:ensure-directory-pathname (autolisp-current-directory))))

(defun %server-leaf (pathname) (values (%server-path-leaf (%server-path-string pathname))))

(defun %drive-letters ()
  "The drives, as strings of one letter; there are none but on Windows."
  (and (uiop:os-windows-p)
       (loop for code from (char-code #\A) to (char-code #\Z)
             for letter = (string (code-char code))
             when (ignore-errors
                   (uiop:directory-exists-p (concatenate 'string letter ":/")))
               collect letter)))

(defun %server-drive (name)
  "The drive NAME, as \"C\", \"C:\" or \"C:\\\", or NIL."
  (find (string-right-trim ":/\\" name) (%drive-letters) :test #'string-equal))

;;; --- Files and folders ----------------------------------------------------------------------------------

(defun %by-server-leaf (pathnames) (sort (copy-list pathnames) #'string-lessp :key #'%server-leaf))
(defun %folder-files (directory) (%by-server-leaf (uiop:directory-files directory)))
(defun %folder-folders (directory) (%by-server-leaf (uiop:subdirectories directory)))

;; the pathname is in a cons: the name of the file can change
(defun %file-object (pathname) (%com-server-object :file (list pathname)))
(defun %folder-object (pathname) (%com-server-object :folder (list pathname)))

(defun %existing-file (path)
  (or (uiop:file-exists-p (%server-pathname path)) (%com-server-error "File not found: ~A" path)))

(defun %existing-folder (path)
  (or (uiop:directory-exists-p (%server-directory path))
      (%com-server-error "Path not found: ~A" path)))

(defun %wild-match-p (pattern name)
  (labels ((match (p n)
             (cond ((= p (length pattern)) (= n (length name)))
                   ((char= #\* (char pattern p))
                    (loop for from from n to (length name) thereis (match (1+ p) from)))
                   ((= n (length name)) nil)
                   (t (and (or (char= #\? (char pattern p))
                               (char-equal (char pattern p) (char name n)))
                           (match (1+ p) (1+ n)))))))
    (match 0 0)))

(defun %matching-paths (path folders)
  "The files, or the FOLDERS, PATH names; its last part may have * and ?. At least one."
  (multiple-value-bind (leaf parent) (%server-path-leaf path)
    (if (find-if (lambda (c) (find c "*?")) leaf)
        (let ((directory (if (string= "" parent)
                             (uiop:ensure-directory-pathname (autolisp-current-directory))
                             (%existing-folder parent))))
          (or (remove-if-not (lambda (one) (%wild-match-p leaf (%server-leaf one)))
                             (if folders (%folder-folders directory) (%folder-files directory)))
              (%com-server-error "~:[File~;Path~] not found: ~A" folders path)))
        (list (if folders (%existing-folder path) (%existing-file path))))))

(defun %copy-target (source destination many)
  "Where SOURCE goes: in DESTINATION when it ends as a folder, or for MANY, else to that name."
  (if (or many (and (plusp (length destination))
                    (find (char destination (1- (length destination))) "/\\")))
      (%join-server-path (%server-path-string (%existing-folder destination)) (%server-leaf source))
      destination))

(defun %copy-one-file (source target overwrite)
  (let ((target (%server-pathname target :as-written)))
    (when (or (uiop:directory-exists-p target)
              (and (uiop:file-exists-p target) (not overwrite)))
      (%com-server-error "File already exists: ~A" (%server-path-string target)))
    (unless (equal (truename source) (ignore-errors (truename target)))
      (with-open-file (input source :element-type '(unsigned-byte 8))
        (with-open-file (output target :direction :output :element-type '(unsigned-byte 8)
                                       :if-exists :supersede)
          (copy-stream-contents input output))))
    target))

(defun %copy-one-folder (source target overwrite)
  (let ((to (%server-directory target :as-written)))
    (when (uiop:string-prefix-p (namestring source) (namestring to))
      (%com-server-error "A folder cannot go into itself"))
    (when (uiop:file-exists-p (%server-pathname target :as-written))
      (%com-server-error "File already exists: ~A" target))
    (labels ((copy (from to)
               (ensure-directories-exist to)
               (dolist (file (uiop:directory-files from))
                 (%copy-one-file file (%join-server-path (%server-path-string to)
                                                         (%server-leaf file))
                                 overwrite))
               (dolist (folder (uiop:subdirectories from))
                 (copy folder (uiop:ensure-directory-pathname
                               (%server-directory
                                (%join-server-path (%server-path-string to) (%server-leaf folder))
                                :as-written))))))
      (copy source to))
    to))

(defun %delete-folder (directory)
  (when (null (rest (pathname-directory directory)))
    (%com-server-error "The root folder cannot be deleted"))
  (uiop:delete-directory-tree directory :validate t)
  nil)

(defun %move-one-file (source target)
  (let ((to (%server-pathname target :as-written)))
    (when (or (uiop:file-exists-p to) (uiop:directory-exists-p to))
      (%com-server-error "File already exists: ~A" target))
    ;; to another disk, a file is not renamed
    (handler-case (%rename-file-as source to)
      (error () (%copy-one-file source target nil) (delete-file source)))
    to))

(defun %move-one-folder (source target)
  (when (uiop:directory-exists-p (%server-directory target :as-written))
    (%com-server-error "File already exists: ~A" target))
  (prog1 (%copy-one-folder source target nil) (%delete-folder source)))

(defun %file-size-in-bytes (pathname)
  (with-open-file (stream pathname :element-type '(unsigned-byte 8)) (file-length stream)))

(defun %folder-size-in-bytes (directory)
  (+ (loop for file in (uiop:directory-files directory) sum (%file-size-in-bytes file))
     (loop for folder in (uiop:subdirectories directory) sum (%folder-size-in-bytes folder))))

(defun %automation-date (universal-time)
  "The days since 1899-12-30, in local time."
  (multiple-value-bind (second minute hour day month year) (decode-universal-time universal-time)
    (/ (float (- (encode-universal-time second minute hour day month year 0)
                 (- (encode-universal-time 0 0 0 1 1 1900 0) (* 2 86400)))
              1d0)
       86400)))

(defun %server-sibling (pathname name)
  "The path of NAME beside PATHNAME."
  (when (or (string= "" name) (find-if (lambda (c) (find c "/\\")) name))
    (%com-server-error "Invalid name ~S" name))
  (%join-server-path (nth-value 1 (%server-path-leaf (%server-path-string pathname))) name))

(macrolet
    ((both (&rest rows)
       `(progn ,@(loop for (name get) in rows
                       append (loop for class in '(:file :folder)
                                    collect `(define-com-property ,class ,name ()
                                               :get (let ((pathname (first data))) ,get)))))))
  (both ("Path" (%server-path-string pathname))
        ("ShortPath" (%server-path-string pathname))
        ("ShortName" (%server-leaf pathname))
        ;; the systems keep no date all of them can tell but the last change
        ("DateLastModified" (%automation-date (file-write-date pathname)))
        ("DateCreated" (%automation-date (file-write-date pathname)))
        ("DateLastAccessed" (%automation-date (file-write-date pathname)))
        ("ParentFolder"
         (let ((parent (nth-value 1 (%server-path-leaf (%server-path-string pathname)))))
           (if (string= "" parent)
               (%com-server-error "The root folder has no parent")
               (%folder-object (%existing-folder parent)))))
        ("Drive"
         (let ((drive (%server-drive (%split-server-path (%server-path-string pathname)))))
           (if drive
               (%com-server-object :drive drive)
               (%com-server-error "There are no drives here"))))))

(define-com-property :file "Name" ()
  :get (%server-leaf (first data))
  :put (setf (first data) (%move-one-file (first data) (%server-sibling (first data) value))))
(define-com-property :folder "Name" ()
  :get (%server-leaf (first data))
  :put (setf (first data) (%move-one-folder (first data) (%server-sibling (first data) value))))

(define-com-property :file "Size" () :get (%file-size-in-bytes (first data)))
(define-com-property :folder "Size" () :get (%folder-size-in-bytes (first data)))
(define-com-property :file "Attributes" () :get 32)
(define-com-property :folder "Attributes" () :get 16)
(define-com-property :folder "Type" () :get "File folder")

(define-com-property :file "Type" ()
  :get (let ((extension (%server-path-extension (%server-leaf (first data)))))
         (cond ((string-equal extension "txt") "Text Document")
               ((string= extension "") "File")
               (t (format nil "~:@(~A~) File" extension)))))

(define-com-property :folder "IsRootFolder" ()
  :get (%com-server-boolean (string= "" (%server-leaf (first data)))))
(define-com-property :folder "Files" () :get (%com-server-object :files (first data)))
(define-com-property :folder "SubFolders" () :get (%com-server-object :subfolders (first data)))

(define-com-method :file "Copy" (destination &optional (overwrite nil given))
  ;; measured: AutoCAD wants both arguments, BricsCAD does not
  (unless given
    (%divergence "host-answer" "VLAX-INVOKE" "the Copy of a File without its second argument"
                 "an error" "the file copied"))
  (when (and (not given) (eq :autocad (%vendor-product)))
    (%com-server-error "Copy: too few arguments"))
  (%copy-one-file (first data) (%copy-target (first data) destination nil)
                  (or (not given) (%com-server-true-p overwrite)))
  nil)

(define-com-method :file "Move" (destination)
  (setf (first data) (%move-one-file (first data) (%copy-target (first data) destination nil)))
  nil)
(define-com-method :file "Delete" (&optional force) (declare (ignore force))
  (delete-file (first data)) nil)
(define-com-method :file "OpenAsTextStream" (&optional (mode 1) (format 0))
  (%open-text-stream (first data) mode (eql format -1)))

(define-com-method :folder "Copy" (destination &optional (overwrite -1))
  (%copy-one-folder (first data) (%copy-target (first data) destination nil)
                    (%com-server-true-p overwrite))
  nil)
(define-com-method :folder "Move" (destination)
  (setf (first data) (%move-one-folder (first data) (%copy-target (first data) destination nil)))
  nil)
(define-com-method :folder "Delete" (&optional force) (declare (ignore force))
  (%delete-folder (first data)))
(define-com-method :folder "CreateTextFile" (name &optional (overwrite -1) (unicode 0))
  (%create-text-file (%join-server-path (%server-path-string (first data)) name)
                     overwrite unicode))

(macrolet
    ((collections (&rest rows)
       `(progn
          ,@(loop for (class lister maker) in rows
                  collect `(define-com-property ,class "Count" () :get (length (,lister data)))
                  collect `(define-com-property ,class "Item" (key)
                             :get (let ((one (and (stringp key)
                                                  (find key (,lister data)
                                                        :key #'%server-leaf :test #'string-equal))))
                                    (if one (,maker one) (%com-server-error "No item ~S" key))))))))
  (collections (:files %folder-files %file-object) (:subfolders %folder-folders %folder-object)))

(define-com-method :subfolders "Add" (name)
  (%create-folder (%join-server-path (%server-path-string data) name)))

;;; --- Drives ------------------------------------------------------------------------------------------------

(define-com-property :drives "Count" () :get (length (%drive-letters)))
(define-com-property :drives "Item" (name)
  :get (%com-server-object :drive (or (%server-drive name) (%com-server-error "No drive ~S" name))))
(define-com-property :drive "DriveLetter" () :get data)
(define-com-property :drive "Path" () :get (concatenate 'string data ":"))
(define-com-property :drive "IsReady" () :get (%com-server-boolean (%server-drive data)))
(define-com-property :drive "RootFolder" ()
  :get (%folder-object (%existing-folder (concatenate 'string data ":\\"))))

;;; --- Scripting.FileSystemObject -------------------------------------------------------------------------------

(defun %create-folder (path)
  (let ((directory (%server-directory path :as-written)))
    (when (or (uiop:directory-exists-p directory)
              (uiop:file-exists-p (%server-pathname path :as-written)))
      (%com-server-error "File already exists: ~A" path))
    ;; only the last folder is made
    (let ((parent (nth-value 1 (%server-path-leaf (%absolute-server-path path)))))
      (%existing-folder parent))
    (ensure-directories-exist directory)
    (%folder-object (uiop:directory-exists-p directory))))

(defun %create-text-file (path overwrite unicode)
  (let ((pathname (%server-pathname path :as-written)))
    (when (and (uiop:file-exists-p pathname) (not (%com-server-true-p overwrite)))
      (%com-server-error "File already exists: ~A" path))
    (%open-text-stream pathname 2 (%com-server-true-p unicode))))

(define-com-property :fso "Drives" () :get (%com-server-object :drives nil))
(define-com-method :fso "GetFileName" (path) (values (%server-path-leaf path)))
(define-com-method :fso "GetBaseName" (path) (%server-path-base path))
(define-com-method :fso "GetExtensionName" (path) (%server-path-extension path))
(define-com-method :fso "GetParentFolderName" (path) (nth-value 1 (%server-path-leaf path)))
(define-com-method :fso "GetDriveName" (path) (values (%split-server-path path)))
(define-com-method :fso "GetAbsolutePathName" (path) (%absolute-server-path path))
(define-com-method :fso "BuildPath" (path name) (%join-server-path path name))
(define-com-method :fso "GetTempName" () (format nil "rad~5,'0X.tmp" (random #x100000)))
(define-com-method :fso "FileExists" (path)
  (%com-server-boolean (and (string/= "" path) (uiop:file-exists-p (%server-pathname path)))))
(define-com-method :fso "FolderExists" (path)
  (%com-server-boolean (and (string/= "" path) (uiop:directory-exists-p (%server-directory path)))))
(define-com-method :fso "DriveExists" (name) (%com-server-boolean (%server-drive name)))
(define-com-method :fso "GetFile" (path) (%file-object (%existing-file path)))
(define-com-method :fso "GetFolder" (path) (%folder-object (%existing-folder path)))
(define-com-method :fso "GetDrive" (name)
  (%com-server-object :drive (or (%server-drive name) (%com-server-error "No drive ~S" name))))

(define-com-method :fso "GetSpecialFolder" (which)
  (let ((windows (uiop:getenv "SystemRoot")))
    (cond ((eql which 2) (%folder-object (uiop:temporary-directory)))
          ((and windows (eql which 0)) (%folder-object (%existing-folder windows)))
          ((and windows (eql which 1))
           (%folder-object (%existing-folder (%join-server-path windows "System32"))))
          (t (%com-server-error "No special folder ~S here" which)))))

(define-com-method :fso "CreateFolder" (path) (%create-folder path))
(define-com-method :fso "CreateTextFile" (path &optional (overwrite -1) (unicode 0))
  (%create-text-file path overwrite unicode))
(define-com-method :fso "OpenTextFile" (path &optional (mode 1) (create 0) (format 0))
  (%open-text-stream (%server-pathname path (if (eql mode 1) :must-exist :as-written))
                     mode (eql format -1) :create (%com-server-true-p create)))

(flet ((each (path folders destination function)
         (let ((sources (%matching-paths path folders)) (many (find-if (lambda (c) (find c "*?")) path)))
           (dolist (source sources)
             (funcall function source
                      (and destination (%copy-target source destination many)))))
         nil))
  (define-com-method :fso "CopyFile" (path destination &optional (overwrite -1))
    (each path nil destination
          (lambda (from to) (%copy-one-file from to (%com-server-true-p overwrite)))))
  (define-com-method :fso "MoveFile" (path destination)
    (each path nil destination #'%move-one-file))
  (define-com-method :fso "DeleteFile" (path &optional force) (declare (ignore force))
    (each path nil nil (lambda (from to) (declare (ignore to)) (delete-file from))))
  (define-com-method :fso "CopyFolder" (path destination &optional (overwrite -1))
    (each path t destination
          (lambda (from to) (%copy-one-folder from to (%com-server-true-p overwrite)))))
  (define-com-method :fso "MoveFolder" (path destination)
    (each path t destination #'%move-one-folder))
  (define-com-method :fso "DeleteFolder" (path &optional force) (declare (ignore force))
    (each path t nil (lambda (from to) (declare (ignore to)) (%delete-folder from)))))

;;; --- WScript.Shell --------------------------------------------------------------------------------------------------

#+(and sbcl win32)
(defun %wide-environment-strings ()
  "The variables of this process, as NAME=VALUE. SB-EXT:POSIX-ENVIRON reads them in the code page of Windows as if they
were UTF-8: an accent in any of them is an error."
  (let ((block (sb-alien:alien-funcall
                (sb-alien:extern-alien "GetEnvironmentStringsW" (function sb-sys:system-area-pointer))))
        (strings '()) (at 0))
    (unwind-protect
         (loop
           (let ((codes (loop for code = (sb-sys:sap-ref-16 block at)
                              do (incf at 2)
                              until (zerop code) collect code)))
             (when (null codes) (return (nreverse strings)))
             (push (map 'string #'code-char codes) strings)))
      (sb-alien:alien-funcall
       (sb-alien:extern-alien "FreeEnvironmentStringsW" (function sb-alien:int sb-sys:system-area-pointer)) block))))

(defun %environment-strings ()
  "The variables of this process, as NAME=VALUE."
  #+(and sbcl win32) (%wide-environment-strings)
  #+(and sbcl (not win32)) (sb-ext:posix-environ)
  #+ecl (ext:environ)
  ;; no function lists them: a child process has the same ones
  #-(or sbcl ecl)
  (remove-if-not (lambda (line) (find #\= line :start (min 1 (length line))))
                 (uiop:run-program (if (uiop:os-windows-p) '("cmd" "/c" "set") '("env"))
                                   :output :lines)))

(defun %forget-environment-variable (name)
  ;; the C library of Windows does not know what was set without it
  #+(and sbcl win32) (%set-environment-variable name "")
  #+(and sbcl (not win32)) (sb-posix:unsetenv name)
  #+ccl (ccl:unsetenv name)
  #+ecl (ext:setenv name nil)
  #-(or sbcl ccl ecl) (setf (uiop:getenv name) ""))

(defun %expand-environment-strings (string)
  "STRING with the values of the variables %NAME% that there are."
  (with-output-to-string (out)
    (loop with start = 0
          for from = (position #\% string :start start)
          for to = (and from (position #\% string :start (1+ from)))
          for value = (and to (< (1+ from) to) (uiop:getenv (subseq string (1+ from) to)))
          do (cond ((null to) (write-string string out :start start) (return))
                   (value (write-string string out :start start :end from)
                          (write-string value out)
                          (setf start (1+ to)))
                   ;; the second % can begin another name
                   (t (write-string string out :start start :end to) (setf start to))))))

(define-com-method :shell "ExpandEnvironmentStrings" (string) (%expand-environment-strings string))

(define-com-property :shell "CurrentDirectory" ()
  :get (%server-current-directory)
  :put (unless (builtin-vl-setcurrentdir
                (make-autolisp-string (namestring (%existing-folder value))))
         (%com-server-error "Path not found: ~A" value)))

(define-com-property :shell "Environment" (&optional kind)
  :get (%com-server-object :environment nil))

(define-com-property :environment "Item" (name)
  :get (or (uiop:getenv name) "")
  :put (%set-environment-variable name (%server-text value)))
(define-com-property :environment "Length" () :get (length (%environment-strings)))
(define-com-method :environment "Remove" (name) (%forget-environment-variable name) nil)

;; measured: Lisp cannot call the Item of these folders, nor SpecialFolders with a name
(define-com-property :shell "SpecialFolders" () :get (%com-server-object :folders nil))

(defun %command-program (command)
  "The first word of COMMAND, out of its quotes."
  (let ((command (string-left-trim " " command)))
    (if (and (plusp (length command)) (char= #\" (char command 0)))
        (subseq command 1 (position #\" command :start 1))
        (subseq command 0 (position #\Space command)))))

(defun %start-command (command &rest options)
  "The process of COMMAND, a line for the shell of the system; an error when there is no such
program. As with STARTAPP, nothing is translated."
  (let ((command (%expand-environment-strings command)))
    (unless (%program-launchable-p (%command-program command))
      (%com-server-error "File not found: ~A" (%command-program command)))
    (apply #'uiop:launch-program command options)))

(define-com-method :shell "Run" (command &optional (window 1) (wait 0))
  (declare (ignore window))
  (let ((process (%start-command command :output nil :error-output nil)))
    (if (%com-server-true-p wait) (uiop:wait-process process) 0)))

(define-com-method :shell "Exec" (command)
  (let ((process (%start-command command :input :stream :output :stream :error-output :stream)))
    (flet ((text (stream direction)
             (%com-server-object :stream (make-text-stream :stream stream :direction direction))))
      (%com-server-object :exec (list process
                                      (text (uiop:process-info-output process) :input)
                                      (text (uiop:process-info-error-output process) :input)
                                      (text (uiop:process-info-input process) :output))))))

(defun %exec-running-p (data)
  "Whether the program runs. It has a moment to end, as it closes its output before that, and a
Lisp program that waits for it asks again and again."
  (loop with process = (first data)
        repeat 20
        while (uiop:process-alive-p process) do (sleep 0.01)
        finally (return (uiop:process-alive-p process))))

(define-com-property :exec "Status" () :get (if (%exec-running-p data) 0 1))
(define-com-property :exec "ExitCode" ()
  :get (if (%exec-running-p data) 0 (uiop:wait-process (first data))))
(define-com-property :exec "ProcessID" () :get (uiop:process-info-pid (first data)))
(define-com-property :exec "StdOut" () :get (second data))
(define-com-property :exec "StdErr" () :get (third data))
(define-com-property :exec "StdIn" () :get (fourth data))
(define-com-method :exec "Terminate" () (uiop:terminate-process (first data)) nil)

(defun %split-registry-name (name)
  "(values KEY VALUE-NAME) of NAME; with a \\ at its end, it is the default value of the key."
  (let ((at (position #\\ name :from-end t)))
    (unless at (%com-server-error "Invalid registry name: ~A" name))
    (values (subseq name 0 at)
            (if (= at (1- (length name))) nil (subseq name (1+ at))))))

(define-com-method :shell "RegRead" (name)
  (multiple-value-bind (key value-name) (%split-registry-name name)
    (let ((stored (host-registry-read (current-evaluation-host) key value-name)))
      (cond ((null stored) (%com-server-error "RegRead: no ~A in the registry" name))
            ;; (TYPE ITEM ...): the bytes, or the strings
            ((consp stored) (mapcar #'%com-server-result (rest stored)))
            (t stored)))))

(define-com-method :shell "RegWrite" (name value &optional (type "REG_SZ"))
  (unless (member type '("REG_SZ" "REG_EXPAND_SZ") :test #'equalp)
    (%com-server-error "RegWrite: only strings can be written here, not ~A" type))
  (multiple-value-bind (key value-name) (%split-registry-name name)
    (unless (host-registry-write (current-evaluation-host) key value-name (%server-text value))
      (%com-server-error "RegWrite: ~A was not written" name)))
  nil)

(define-com-method :shell "RegDelete" (name)
  (multiple-value-bind (key value-name) (%split-registry-name name)
    (unless (host-registry-delete (current-evaluation-host) key value-name)
      (%com-server-error "RegDelete: no ~A in the registry" name)))
  nil)

(define-com-method :shell "Popup" (text &optional seconds title kind)
  ;; the button is OK
  (declare (ignore seconds title kind))
  (builtin-alert (make-autolisp-string (%server-text text)))
  1)

(macrolet ((refused (&rest names)
             `(progn ,@(loop for name in names
                             collect `(define-com-method :shell ,name (&optional a b c)
                                        (declare (ignore a b c))
                                        (%com-server-error "~A is not available here" ,name))))))
  (refused "SendKeys" "AppActivate" "CreateShortcut" "LogEvent"))

;;; --- Creation ----------------------------------------------------------------------------------------------------------

(defun %com-servers-available-p ()
  "Not under a dialect of another system than Windows: measured on BricsCAD V26, macOS;
SPEC-UNCERTAIN: BricsCAD on Linux is supposed alike."
  (not (member (ignore-errors
                (clautolisp.autolisp-reader:autolisp-dialect-platform (current-evaluation-dialect)))
               '(:macos :linux))))

(defun make-com-server (progid)
  "A new object of the server PROGID, or NIL when it is none of this file."
  (when (%com-servers-available-p)
    (cond ((member progid '("WScript.Shell" "WScript.Shell.1") :test #'equalp)
           (%com-server-object :shell nil))
          ((equalp progid "Scripting.Dictionary")
           (%com-server-object :dictionary (make-scripting-dictionary)))
          ((equalp progid "Scripting.FileSystemObject") (%com-server-object :fso nil)))))
