;;;; command-block-to-xref.lisp -- -BLOCKTOXREF of BricsCAD: an external reference in place of a block.
;;;; Measured in BricsCAD V25: probes/sunset/probe-block-to-xref.lsp, -2 to -6.lsp. AutoCAD does not have the command.

(in-package #:clautolisp.cador)

(defun %put-block-aside (host name)
  "Give the block NAME, and its inserts, a name without a meaning, which is returned: NAME is free then."
  (let ((aside (%allocate-anonymous-block-name host)) (mapping (make-hash-table :test #'equalp)))
    (setf (gethash (cons :block-record (string-upcase name)) mapping) aside)
    (%rename-records (cador-active-drawing host) mapping)
    (remhash (concatenate 'string "BLOCK:" (string-upcase name)) (cador-live-collection-ids host))
    (%put-block-header-group host aside 70 (logior 1 (%block-flags host aside)))
    aside))

(defun %drop-block-without-inserts (host name)
  (when (and (%known-block-name host name) (null (%inserts-of host name)))
    (%block-delete host (%block-object host name))))

(defun %free-reference-name (host name)
  "NAME, or NAME-1 and so on when there is a block of that name that is no reference."
  (loop for number from 0
        for free = (format nil "~A~@[-~D~]" name (and (plusp number) number))
        for there = (%known-block-name host free)
        when (or (null there) (and (zerop number) (%external-reference-p host there)))
          return (progn (when (plusp number)
                          (%command-notice host "There is a block ~A already: the reference gets the name ~A" name free))
                        (or there free))))

(defun %refer-to-file (host path file name entities purge)
  "Put the reference NAME to FILE, of which PATH is kept, in the place of the blocks of the inserts ENTITIES. PURGE: the names of the
blocks that go when nothing uses them any more."
  (let ((name (%free-reference-name host name)))
    (multiple-value-bind (donep reason) (cador-define-external-reference host path name nil file)
      (cond (donep
             (dolist (entity entities) (%change-entity entity (%put-group (entity-handle-data entity) 2 name)))
             (dolist (block purge) (%drop-block-without-inserts host block)))
            (t (%command-notice host "~A" reason))))))

(defun %block-names-of (entities)
  (remove-duplicates (mapcar (lambda (entity) (%entity-group-value entity 2)) entities) :test #'string-equal :from-end t))

;;; --- The files of blocks --------------------------------------------------------------------------------------------------------

(defun %drawing-folder (host)
  "The folder of the drawing, or the one where the program runs, as a text that ends with a slash."
  (let ((drawing (clautolisp.drawing:drawing-path (cador-active-drawing host))))
    (substitute #\/ #\\ (uiop:native-namestring (if drawing (uiop:pathname-directory-pathname drawing) (uiop:getcwd))))))

(defun %text-of-file-name (name) (substitute-if #\_ (lambda (c) (find c "\\/:*?\"<>|")) name))

(defun %free-file-name (folder name)
  "NAME.dwg, or NAME(1).dwg and so on when there is such a file in FOLDER."
  (loop for number from 0
        for file = (format nil "~A~@[(~D)~].dwg" (%text-of-file-name name) (and (plusp number) number))
        unless (probe-file (uiop:parse-native-namestring (concatenate 'string folder file))) return file))

(defun %block-as-reference (host name path file purge)
  "Write the block NAME to FILE, which becomes a reference of that name; PATH is kept for it."
  (let* ((drawing (cador-active-drawing host))
         (base (%3d (or (%block-header-group host name 10) (list 0d0 0d0 0d0)))))
    (cond ((handler-case (progn (%write-block-file host file drawing name (%translation 0.0d0 0.0d0 0.0d0) :insertion-base base) t)
             (error () nil))
           (%command-notice host "The block '~A' is saved in ~A" name path)
           (let* ((aside (%put-block-aside host name)) (inserts (%inserts-of host aside)))
             (%refer-to-file host path (probe-file (uiop:parse-native-namestring file)) name inserts (and purge (list aside)))))
          (t (%note-refused-input "~A, for the file of a block: it cannot be written" path)))))

(defun %answer-file-of-block (host name)
  "(values PATH FILE) for the block NAME: RETURN is a file of its name in the folder of the drawing. NIL when it shall not be written."
  (let* ((folder (%drawing-folder host)) (default (concatenate 'string folder (%text-of-file-name name) ".dwg"))
         (answer (substitute #\/ #\\ (%answer-line host)))
         (path (cond ((string= answer "") default) ((%drawing-type (%file-base answer)) answer) (t (concatenate 'string answer ".dwg"))))
         (file (if (%file-name-p path) path (concatenate 'string folder path))))
    (cond ((not (uiop:directory-exists-p (uiop:pathname-directory-pathname (uiop:parse-native-namestring file))))
           (%note-refused-input "~A, for the file of a block: there is no such folder" path) nil)
          ((or (not (probe-file (uiop:parse-native-namestring file))) (%answer-yes-p nil)) (values path file)))))

(defun %convert-blocks (host names ask)
  "Each block of NAMES becomes a file, and a reference to it. Nothing is written before the last answer."
  (let* ((purge (%answer-yes-p t)) (folder (%drawing-folder host))
         (files (if ask
                    (loop for name in names
                          for (path file) = (multiple-value-list (%answer-file-of-block host name))
                          ;; the command ends there, and the blocks before it are done
                          while path collect (list name (%path-as-kept host path) file))
                    (loop for name in names for path = (%free-file-name folder name)
                          collect (list name path (concatenate 'string folder path))))))
    (unless (%input-ended-early-p)
      (loop for (name path file) in files do (%block-as-reference host name path file purge)))))

;;; --- The command ----------------------------------------------------------------------------------------------------------------

(defun %refer-to-answer (host blocks entities)
  "Ask for the file that comes in place of BLOCKS for the inserts ENTITIES, and whether to purge. A file that is not there ends the
command, and so does a name without an extension."
  (let* ((answer (%answer-line host)) (path (substitute #\/ #\\ answer))
         (file (and (%drawing-type (%file-base path)) (%attached-file host path))))
    (cond (file
           (let ((purge (%answer-yes-p t)) (full (if (%file-name-p path) answer (uiop:native-namestring file))))
             (%refer-to-file host (%path-as-kept host full) file (%file-block-name path) entities (and purge blocks))))
          ((string/= answer "") (%note-refused-input "~A, for a reference: there is no such drawing file" answer)))))

(defun %answer-inserts (host)
  "The inserts of a selection; it is asked for again when there are none."
  (loop (let* ((before *answers*) (some (remove-if-not #'%insert-entity-p (%answer-selection host))))
          (cond (some (return some))
                ((or (null *answers*) (%note-input-end (first *answers*))) (throw 'no-more-answers t))
                ;; no way to select: refused
                ((eq before *answers*) (pop *answers*))))))

(defun %own-block-p (host name)
  "Whether NAME is a block of the drawing that can be a file: no reference."
  (not (%external-reference-p host name)))

(defun %cmd-blocktoxref (host tokens)
  "-BLOCKTOXREF of BricsCAD: a block, the file that comes in its place, and whether to purge. After *: by Name or the Selected inserts,
and Conversion, where the block itself becomes the file."
  (let ((*answers* tokens) (convert nil) (ask nil))
    (catch 'no-more-answers
      (loop
        (multiple-value-bind (old key) (%answer-block-name host (constantly t))
          (cond (old (if (and convert (%own-block-p host old)) (%convert-blocks host (list old) ask) (%refer-to-answer host (list old) (%inserts-of host old)))
                     (return))
                ((null key) (return)))
          (when (loop
                  ;; SIMilar and Keep are for blocks with parameters, which are not here
                  (case (nth-value 1 (%answer '() '(:selected "s" "selected") '(:similar "sim" "similar") '(:keep "k" "keep")
                                              '(:conversion "c" "conversion") '(:name "n" "name")))
                    (:selected (return t))
                    ((:similar :keep) (%answer-yes-p nil))
                    (:conversion (when (setf convert (%answer-yes-p nil)) (setf ask (%answer-yes-p nil))))
                    (t (return nil))))
            (let* ((entities (%answer-inserts host)) (blocks (%block-names-of entities)))
              (if convert
                  (%convert-blocks host (remove-if-not (lambda (name) (%own-block-p host name)) blocks) ask)
                  (%refer-to-answer host blocks entities)))
            (return)))))
    *answers*))

(define-cador-command "-BLOCKTOXREF" '%cmd-blocktoxref)
