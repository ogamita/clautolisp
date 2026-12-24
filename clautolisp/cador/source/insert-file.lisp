(in-package #:clautolisp.cador)

;;;; insert-file.lisp -- blocks from drawing files: INSERT, -INSERT and
;;;; vla-InsertBlock with the name of a file, external references.

(defun %find-support-file (candidates)
  "The path of the first of the files CANDIDATES that exists, as it is or in one of the
support directories; NIL when there is none."
  (let ((directories (ignore-errors (clautolisp.autolisp-runtime:autolisp-support-paths))))
    (flet ((present (name &optional directory)
             (ignore-errors
              (let ((path (uiop:parse-native-namestring name)))
                (uiop:file-exists-p
                 (if directory
                     (merge-pathnames path (uiop:ensure-directory-pathname directory))
                     path))))))
      (loop for candidate in candidates
            thereis (or (present candidate)
                        (loop for directory in directories
                              thereis (present candidate directory)))))))

(defun %file-base (path)
  "The name of the file PATH, without its directory."
  (let ((slash (position-if (lambda (c) (find c "/\\:")) path :from-end t)))
    (if slash (subseq path (1+ slash)) path)))

(defun %drawing-type (name)
  "Where the extension of a drawing file starts in NAME; NIL when it has none."
  (loop for type in '(".dwg" ".dxf" ".dwt" ".dws")
        for start = (- (length name) (length type))
        when (and (plusp start) (string-equal type name :start2 start))
          return start))

(defun %file-block-name (path)
  "The name of the block that the drawing in the file PATH becomes."
  (let ((base (%file-base path)))
    (subseq base 0 (%drawing-type base))))

(defun cador-find-drawing-file (name)
  "The path of the drawing file NAME, a DWG when it has no extension; NIL when there is
none."
  (let ((name (substitute #\/ #\\ name)))
    (and (string/= (%file-base name) "")
         (%find-support-file (if (%drawing-type (%file-base name))
                                 (list name)
                                 (list (concatenate 'string name ".dwg")))))))

(defun %move-block-to-origin (host name)
  "Move the contents of the block NAME so that its base point is the origin, as AutoCAD
2022 does with an inserted drawing."
  (let* ((drawing (cador-active-drawing host))
         (cell (assoc 10 (clautolisp.drawing:find-block drawing name)))
         (base (cdr cell)))
    (unless (every #'zerop base)
      (destructuring-bind (x y z) base
        ;; a definition being made: no change to notify
        (let ((*pending-modified-entities* '()))
         (dolist (entity (clautolisp.drawing:block-entities drawing name))
           (unless (member (entity-handle-kind entity) '(:attrib :vertex :seqend))
             (%entity-translate host entity (- x) (- y) (- z))))))
      (setf (cdr cell) (list 0d0 0d0 0d0)))))

(defun cador-define-block-from-file (host name block-name)
  "Make the drawing in the file NAME the block BLOCK-NAME of the current drawing, or
replace that block. T when done. Otherwise NIL and why, a string."
  (let ((path (cador-find-drawing-file name)))
    (if (null path)
        (values nil (format nil "there is no drawing file ~A" name))
        (handler-case
            (let ((source (clautolisp.drawing:read-drawing path)))
              (funcall '%call-with-insert-events
                       host source path block-name
                       (lambda ()
                         (clautolisp.drawing:insert-drawing
                          (cador-active-drawing host) source block-name)
                         (%move-block-to-origin host block-name)))
              t)
          (clautolisp.drawing:drawing-error (condition)
            (values nil (princ-to-string condition)))
          (error ()
            (values nil (format nil "the drawing file ~A cannot be read" name)))))))

;;; -XREF and the commands of the images write a path that is given in full relative to the drawing, when that has a
;;; name and REFPATHTYPE is 1; ActiveX and the options Path write it as it is. Measured in AutoCAD 2022, BricsCAD V25.2
;;; and V27: probes/sunset/probe-hatches-fence-xref-paths.lsp. The values 0 (in full) and 2 (the name alone) of
;;; REFPATHTYPE are as documented, not measured.

(defun %path-as-kept (host path)
  "The PATH of a reference or an image, as a command writes it in the drawing."
  (let ((drawing (clautolisp.drawing:drawing-path (cador-active-drawing host)))
        (mode (%sysvar-value host "REFPATHTYPE" 1)))
    (flet ((parts (path) (remove "" (uiop:split-string path :separator "/\\") :test #'string=))
           (full-p (path) (or (find (char path 0) "/\\") (and (< 1 (length path)) (char= #\: (char path 1)))))
           (same-p (one other) (if (find #\: one) (string-equal one other) (string= one other))))
      (cond
        ((or (string= path "") (not (full-p path))) path)
        ((eql mode 2) (first (last (parts path))))
        ((or (not (eql mode 1)) (null drawing)) path)
        (t
         (let* ((to (parts path)) (from (butlast (parts (uiop:native-namestring drawing))))
                (common (or (mismatch from to :test #'same-p) (length from)))
                (separator (if (or (find #\\ path) (find #\: path)) "\\" "/")))
           (if (and (= 0 common) (or (find #\: (first to)) (find #\: (or (first from) ""))))
               ;; on another drive
               path
               (format nil "~{~A~}~{~A~}"
                       (if (= common (length from))
                           (list "." separator)
                           (loop repeat (- (length from) common) collect ".." collect separator))
                       (loop for (part . more) on (nthcdr common to)
                             collect part when more collect separator)))))))))

(defun cador-define-external-reference (host name block-name &optional overlayp file)
  "Make BLOCK-NAME a reference to the drawing file NAME, with its base point, and load
it (external-references.lisp). T when done; NIL and why when there is no such file, or a block
of that name that is something else."
  (when (find #\= name)
    (return-from cador-define-external-reference
      (values nil (format nil "~A is not the name of a file" name))))
  (let* ((drawing (cador-active-drawing host))
         (record (cador-find-table-record host :block-record block-name))
         (path (or file (cador-find-drawing-file name)))
         (source (and path (ignore-errors (clautolisp.drawing:read-drawing path)))))
    (when (and (null path) (not (string= name "")))
      (%report-reference "COMMAND" "a reference to a file that is not there" "it is refused"
                         "the reference is there, and not loaded"))
    (cond ((and (null path) (or (string= name "") (not (%command-bricscad-p))))
           (values nil (format nil "there is no drawing file ~A" name)))
          ((and path (null source))
           (values nil (format nil "the drawing file ~A cannot be read" name)))
          ((clautolisp.drawing:layout-block-name-p block-name)
           (values nil (format nil "~A is not the name of a block" block-name)))
          (record
           (let ((flags (%data-group-value
                         (or (clautolisp.drawing:find-block drawing block-name)
                             (symbol-table-record-data record))
                         70)))
             (if (and (integerp flags) (logtest flags 4))
                 t
                 (values nil (format nil "~A is a block" block-name)))))
          (t
           ;; the flags and the base point of AutoCAD 2022: 32, the file was found
           (let* ((base (and source (clautolisp.drawing:drawing-variable source "INSBASE")))
                  (units (and source (clautolisp.drawing:drawing-variable source "INSUNITS")))
                  (header (list (cons 0 "BLOCK") (cons 8 "0") (cons 2 block-name)
                                (cons 70 (+ (if overlayp 12 4) (if source 32 0)))
                                (cons 10 (if (consp base)
                                             (mapcar (lambda (x) (coerce x 'double-float))
                                                     base)
                                             (list 0d0 0d0 0d0)))
                                (cons 1 name))))
             (cador-add-table-record
              host (make-symbol-table-record
                    :kind :block-record :name block-name
                    :data (list (cons 0 "BLOCK_RECORD") (cons 2 block-name)
                                (cons 70 (if (integerp units) units 0))
                                (cons 280 1) (cons 281 0))))
             (clautolisp.drawing:add-block drawing block-name header)
             (when source (funcall '%load-reference host block-name source path))
             t)))))

(defun %file-name-p (name)
  "Whether NAME has a directory: it cannot be that of a block."
  (and (find-if (lambda (c) (find c "/\\:")) name) t))

(defun %insert-command-block (host answer)
  "The name of the block that ANSWER to INSERT's first question is for, once it is
defined: BLOCK, FILE, BLOCK=FILE or BLOCK=, which reads the file BLOCK again. NIL, after
a word, when the file cannot be used."
  (let ((equal-sign (position #\= answer)))
    (flet ((defined (file name)
             (multiple-value-bind (donep reason)
                 (cador-define-block-from-file host file name)
               (cond (donep name)
                     (t (%command-notice host "~A" reason) nil))))
           (present-p (name)
             (or (cador-find-table-record host :block-record name)
                 (find-block-definition-p host name))))
      (if equal-sign
          (let ((name (subseq answer 0 equal-sign))
                (file (subseq answer (1+ equal-sign))))
            (defined (if (string= file "") name file) name))
          (let ((name (if (%file-name-p answer) (%file-block-name answer) answer)))
            (cond ((present-p name) name)
                  ((%file-name-p answer) (defined answer name))
                  ;; a word alone may be a file of the support path
                  ((cador-find-drawing-file answer)
                   (defined answer (%file-block-name answer)))
                  ;; as before: a reference to a block that is not there
                  (t name)))))))

(defparameter *insertion-units*
  '(nil 25.4d-3 0.3048d0 1609.344d0 1d-3 1d-2 1d0 1d3 25.4d-9 25.4d-6 0.9144d0
    1d-10 1d-9 1d-6 1d-1 1d1 1d2 1d9 149597870700d0 9.4607304725808d15
    3.0856775814913673d16)
  "What each value of INSUNITS is in metres: 1 inch, 2 foot, 3 mile, 4 mm, 5 cm, 6 m, 7
km, 8 microinch, 9 mil, 10 yard, 11 angstrom, 12 nm, 13 micron, 14 dm, 15 dam, 16 hm, 17
Gm, 18 astronomical unit, 19 light year, 20 parsec.")

(defun %insertion-factor (host name)
  "What INSERT multiplies its scales with, for the units of the block NAME and those of
the drawing; 1 when one of them is not known."
  (flet ((variable (name)
           (let ((cell (ignore-errors (cador-sysvar host name))))
             (and cell (sysvar-cell-value cell))))
         (metres (units)
           (and (integerp units) (<= 1 units 20) (nth units *insertion-units*))))
    (let* ((units (variable "INSUNITS"))
           (from (metres (clautolisp.drawing:block-units (cador-active-drawing host)
                                                         name)))
           (to (metres (if (eql 0 units) (variable "INSUNITSDEFTARGET") units))))
      (if (and from to) (/ from to) 1d0))))

(defun %place-block (host name point xs ys zs rotation
                     &key owner (layer "0") (texts :default))
  "Make an INSERT of the block NAME, with an ATTRIB for each of its ATTDEFs that is not
constant, in the block OWNER, or the model space. The attributes have their default
values, or TEXTS: a string for all of them, or a list, where NIL is the default. Return the ename of the INSERT; NIL when it cannot be."
  (let ((attdefs (%block-attdefs host name))
        (base (%data-group-value
               (clautolisp.drawing:find-block (cador-active-drawing host) name) 10)))
    (multiple-value-bind (entity ename)
        (%host-add-entity
         host
         (append (list (cons 0 "INSERT") (cons 8 layer) (cons 2 name)
                       (cons 10 (copy-list point))
                       (cons 41 xs) (cons 42 ys) (cons 43 zs) (cons 50 rotation))
                 (and attdefs (list (cons 66 1))))
         'insert-block owner)
      (when entity
        (cond
          (attdefs
           (dolist (attdef attdefs)
             (let ((data (%attrib-from-attdef attdef point xs ys zs rotation
                                               (and (= 3 (length base)) base))))
               (%host-add-entity host
                                 (let ((text (if (consp texts) (pop texts) texts)))
                                   (if (stringp text)
                                       (substitute (cons 1 text) 1 data :key #'car)
                                       data))
                                 'insert-block owner)))
           (%host-add-entity host (list (cons 0 "SEQEND") (cons 8 layer))
                             'insert-block owner))
          ;; nothing follows the INSERT: what is made next is not in it
          (t (setf (cador-open-complex-handle host) nil)))
        (funcall '%annotate-new-entity host entity)
        ename))))

(defun cador-insert-block (host name point rotation &key (attributes :default))
  "Insert the block NAME at POINT in the model space, on the current layer, with the
scale 1; ROTATION is in radians. ATTRIBUTES is the text of its attributes. Return the
ename of the INSERT, or NIL."
  (%place-block host name point 1d0 1d0 1d0 (coerce rotation 'double-float)
                :layer (%current-layer-name host) :texts attributes))
