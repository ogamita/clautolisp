;;;; command-entity-data.lisp -- DELEDATA, COPYEDATA and MOVEEDATA of BricsCAD, -PSETUPIN.
;;;; Measured on 2026-12-27 on AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-more-commands-30.lsp and -31.lsp.

(in-package #:clautolisp.cador)

;;; --- Extended data of applications (BricsCAD) ---------------------------------------------------------------------------

(defun %answer-application-name (host)
  "The name of an application, there or not, or * for all of them. ? and RETURN list them; after a list a RETURN ends the command."
  (let ((listed nil))
    (loop
      (let ((token (first *answers*)))
        (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers t))
        (pop *answers*)
        (cond ((and listed (equal "" token)) (throw 'no-more-answers t))
              ((member token '("" "?") :test #'equal)
               (setf listed t)
               (%say "Registered applications:")
               (dolist (name (%table-names (cador-active-drawing host) :appid)) (%say "~A" name)))
              ;; COMMAND gives an entity as its handle, and that is refused
              ((and (stringp token) (not (cador-find-table-record host :appid token))
                    (string/= token "*") (safe-find-entity (cador-active-drawing host) token)))
              ((%text-token token) (return (%answer-text token))))))))

(defun %data-of-applications (entity name)
  "The extended data of ENTITY, those of the application NAME only unless it is *."
  (let ((groups (%xdata-groups entity)))
    (if (equal "*" name) groups (remove name groups :key #'first :test-not #'string-equal))))

(defun %drop-data-of-applications (host entity groups)
  (when groups
    (let ((data (entity-handle-data entity)))
      (loop for (name) in groups do (setf data (%put-xdata host data name '())))
      (%change-entity entity data))))

(defun %cmd-deledata (host tokens)
  "DELEDATA: the name of an application, and the objects that lose its data."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let ((name (%answer-application-name host)))
        (dolist (entity (%answer-selection host))
          (%drop-data-of-applications host entity (%data-of-applications entity name)))))
    *answers*))

(defun %give-entity-data (host tokens moved)
  "COPYEDATA, and MOVEEDATA when MOVED: the name of an application, the object that has its data, and those that get them."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (loop
        (let* ((name (%answer-application-name host)) (source (%next-pick host #'identity))
               (groups (copy-tree (%data-of-applications source name))))
          (cond (groups
                 (let ((targets (remove source (%answer-selection host))))
                   (when (and moved targets) (%drop-data-of-applications host source groups))
                   (dolist (target targets)
                     (let ((data (entity-handle-data target)))
                       (loop for (application . pairs) in groups
                             do (when (%application-xdata data application)
                                  ;; it asks something that no script can answer; here the new data replace the others
                                  (clautolisp.autolisp-runtime:report-vendor-crash
                                   (if moved "MOVEEDATA" "COPYEDATA") "an object that has data of the application" :bricscad
                                   "BricsCAD stops in a script" :signal-p nil))
                                (setf data (%put-xdata host data application (copy-tree pairs))))
                       (%change-entity target data))))
                 (return))
                (t (%command-notice host "No data with application name \"~A\" associated with entity." name)
                   ;; only COPYEDATA asks again
                   (when moved (return)))))))
    *answers*))

(defun %cmd-copyedata (host tokens) (%give-entity-data host tokens nil))
(defun %cmd-moveedata (host tokens) (%give-entity-data host tokens t))

;;; --- Page setups of another drawing --------------------------------------------------------------------------------------

(defun %page-setup-dictionary (host)
  "The handle of the dictionary of the page setups, made when it is not there."
  (%ensure-root-dictionary host)
  (let ((handle (%named-object-handle host "ACAD_PLOTSETTINGS")))
    (unless (and handle (%live-handle-p host handle))
      (%add-dictionary-object host (%named-object-handle host) "ACAD_PLOTSETTINGS" (%dictionary-dxf))
      (setf handle (%named-object-handle host "ACAD_PLOTSETTINGS")))
    handle))

(defun %page-setups-in-file (host source)
  "The (NAME . GROUPS) of the page setups of the drawing SOURCE, without what leads to an object."
  (%call-in-drawing
   host source
   (lambda ()
     (let ((dictionary (%named-object-handle host "ACAD_PLOTSETTINGS")))
       (when dictionary
         (loop for (name . handle) in (%dictionary-entries host dictionary)
               for entity = (safe-find-entity source handle)
               collect (cons name (loop for pair in (member '(100 . "AcDbPlotSettings") (entity-handle-data entity) :test #'equal)
                                        unless (or (xdata-cell-p pair) (<= 320 (car pair) 369)) collect (copy-tree pair)))))))))

(defun %answer-file-name ()
  "The next text, or the end of the command."
  (loop
    (let ((token (pop *answers*)))
      (cond ((or (null token) (equal "" token) (%note-input-end token)) (throw 'no-more-answers t))
            ((%text-token token) (return (%answer-text token)))))))

(defun %import-page-setup (host name groups)
  "Put the page setup NAME of the GROUPS into the drawing. One of that name is redefined when the answer says so; NIL when it does not."
  (let* ((dictionary (%page-setup-dictionary host))
         (present (cdr (assoc name (%dictionary-entries host dictionary) :test #'string-equal))))
    (cond ((null present)
           (%add-dictionary-object host dictionary name (cons (cons 0 "PLOTSETTINGS") groups)) t)
          ((%answer-yes-p nil)
           (let* ((entity (safe-find-entity (cador-active-drawing host) present)) (data (entity-handle-data entity)))
             (%change-entity entity (append (ldiff data (member '(100 . "AcDbPlotSettings") data :test #'equal)) groups)) t)))))

(defun %page-setup-file (host file)
  "The drawing in FILE, or NIL. Only AutoCAD adds .dwg to a name without extension."
  (when (or (%drawing-type (%file-base (substitute #\/ #\\ file)))
            (progn (%report-edit-option "a file without .dwg for -PSETUPIN" "it is added" "the file is not found")
                   (not (%command-bricscad-p))))
    (let ((path (cador-find-drawing-file file)))
      (or (and path (ignore-errors (clautolisp.drawing:read-drawing path)))
          (%command-notice host "Unable to find requested file: ~S" file)))))

(defun %named-page-setups (there answer)
  "Those of the page setups THERE that ANSWER names, with commas, or all of them for *."
  (if (equal "*" answer)
      there
      (loop for part in (uiop:split-string answer :separator ",")
            for setup = (assoc (string-trim " " part) there :test #'string-equal)
            when setup collect setup)))

(defun %import-page-setups (host setups)
  "Import SETUPS. Whether the command ends: BricsCAD asks for names again after a No."
  (let ((refused nil))
    (loop for (name . groups) in setups
          do (unless (%import-page-setup host name groups) (setf refused t)))
    (when refused
      (%report-edit-option "No for a page setup of -PSETUPIN that is there" "the command ends" "it asks for names again"))
    (not (and refused (%command-bricscad-p)))))

(defun %cmd-psetupin (host tokens)
  "-PSETUPIN: a drawing file, then the names of its page setups that come into the drawing, with commas, or * for all of them."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((file (%answer-file-name)) (source (%page-setup-file host file)))
        (when source
          (loop with there = (%page-setups-in-file host source)
                for answer = (%answer-file-name)
                for wanted = (%named-page-setups there answer)
                do (cond ((equal "?" answer)
                          (%say "User defined page setups in drawing:")
                          (loop for (name) in there do (%say "~A" name)))
                         ((null wanted)
                          (%command-notice host "The specified page setup ~S was not found in the source ~A file." answer file))
                         ((%import-page-setups host wanted) (return)))))))
    *answers*))

(define-cador-command "DELEDATA" '%cmd-deledata)
(define-cador-command "COPYEDATA" '%cmd-copyedata)
(define-cador-command "MOVEEDATA" '%cmd-moveedata)
(define-cador-command "-PSETUPIN" '%cmd-psetupin)
