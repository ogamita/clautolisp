(in-package #:clautolisp.cador)

;;;; File and customisation commands (alref Phase 4 S3): NEW, OPEN,
;;;; MENULOAD, CUILOAD.
;;;;
;;;; cador owns the documents; a UI layered over it (cadtui) is told what
;;;; happened through *CADOR-COMMAND-UI-HOOK*, so the headless core never
;;;; depends on a UI. With FILEDIA 0 -- the only mode a driven command
;;;; has -- the vendors prompt on the command line: NEW for a template
;;;; ("." for none, RETURN for the default), OPEN for a drawing name,
;;;; MENULOAD / CUILOAD for a customisation file.

(defvar *cador-command-ui-hook* nil
  "NIL, or a function (HOST EVENT &rest ARGS) a UI installs to mirror the
file commands: EVENT :DOCUMENT-OPENED (KEY), :MENU-LOADED (FORMS PATH).")

(defun %notify-ui (host event &rest args)
  (when *cador-command-ui-hook*
    (apply *cador-command-ui-hook* host event args)))

(defun %open-and-activate (host key drawing)
  "Register DRAWING as document KEY and make it current -- at the next
top-level read when a LISP session drives HOST (the running routine finishes
in its own drawing, as in AutoCAD: deferred-document-lifecycle-command-
semantics, option A), at once otherwise."
  (cador-prepare-document-drawing host drawing)
  (setf (cador-documents host)
        (append (cador-documents host) (list (cons key drawing))))
  (clautolisp.autolisp-host:request-host-document-activation host key)
  (%notify-ui host :document-opened key)
  key)

;;; NEW: an optional template answer (a path, "." for none, RETURN for the
;;; default); opens a new drawing and makes it current, as the vendors do.
(defun %cmd-new (host tokens)
  (let ((template (first tokens)))
    (when (and (stringp template) (not (%command-name-p template)))
      (pop tokens))
    (let* ((name (%cador-next-drawing-name host))
           (key (%cador-fresh-document-key host name))
           (drawing
             (if (and (stringp template) (plusp (length template))
                      (not (string= template ".")) (probe-file template))
                 (clautolisp.drawing:make-drawing-from-template :name name :template template)
                 (cador-make-new-drawing host :name name))))
      (%open-and-activate host key drawing))
    tokens))

;;; OPEN: a drawing file name; read (DXF or DWG, sniffed) and made current.
;;; An unreadable file opens nothing.
(defun %cmd-open (host tokens)
  (let ((path (first tokens)))
    (when (and (stringp path) (plusp (length path)))
      (pop tokens)
      (let ((key (ignore-errors (host-open-document-from-file host path))))
        (when key
          (clautolisp.autolisp-host:request-host-document-activation host key))))
    tokens))

;;; MENULOAD / CUILOAD: a customisation file. cadtui's format is the spec's
;;; "simplified CUIX/MNU" (Roadmap 6): the data description its menu bar
;;; and bands are built from -- (:menu-bar ...) and (:band ...) forms, read
;;; as data (*READ-EVAL* off). Real .cuix / .mnu files are not parsed.
(defun read-customisation-file (path)
  "The (:menu-bar ...) / (:band ...) forms in PATH, or NIL if unreadable."
  (ignore-errors
   (with-open-file (in path :external-format :utf-8)
     (let ((*read-eval* nil)
           (*package* (find-package "KEYWORD")))
       (loop for form = (read in nil in)
             until (eq form in)
             when (and (consp form) (member (first form) '(:menu-bar :band)))
               collect form)))))

(defun %cmd-menuload (host tokens)
  (let ((path (first tokens)))
    (when (and (stringp path) (plusp (length path)))
      (pop tokens)
      (let ((forms (read-customisation-file path)))
        (when forms (%notify-ui host :menu-loaded forms path))))
    tokens))

(defun %command-name-p (token)
  "Whether TOKEN names a command the engine knows (so it is not an answer)."
  (let ((name (%command-name token)))
    (and name (gethash name *cador-commands*) t)))

;;; --- Saving and closing (multi-document slice 4) -----------------------
;;;
;;; With FILEDIA 0 the vendors prompt on the command line, and a driven
;;; command answers the prompts in order:
;;;   QSAVE     -- a titled drawing is written to its file; an untitled one
;;;                takes a file name;
;;;   SAVE      -- "Save drawing as": a file name, RETURN for the current one;
;;;   SAVEAS    -- an optional file format (DXF, or a release: 2018, 2013,
;;;                2010, 2007, 2004, 2000), then the file name (RETURN: the
;;;                current one);
;;;   CLOSE     -- a modified drawing asks "Save changes?": Y (then a file name
;;;                if untitled) or N; the next open drawing becomes current;
;;;   CLOSEALL  -- the same question for each modified drawing.
;;; A clautolisp session always has a drawing: closing the last one opens a
;;; fresh untitled drawing first (AutoCAD is left with none).

(defparameter *saveas-format-answers*
  '(("DXF" :dxf-ascii nil) ("2018" nil :ac1032) ("2013" nil :ac1027) ("2010" nil :ac1024)
    ("2007" nil :ac1021) ("2004" nil :ac1018) ("2000" nil :ac1015))
  "SAVEAS file-format answers -> (FORMAT VERSION).")

(defun %drawing-current-path (drawing)
  (let ((path (clautolisp.drawing:drawing-path drawing)))
    (if path
        (namestring path)
        (namestring (merge-pathnames (clautolisp.drawing:drawing-name drawing)
                                     (uiop:getcwd))))))

(defun %file-answer-p (token)
  (and (stringp token) (plusp (length token)) (not (%command-name-p token))))

(defun %cmd-qsave (host tokens)
  (let ((drawing (cador-active-drawing host)))
    (cond
      ((clautolisp.drawing:drawing-path drawing)
       (cador-save-drawing host drawing (namestring (clautolisp.drawing:drawing-path drawing))))
      ((%file-answer-p (first tokens))
       (cador-save-drawing host drawing (pop tokens)))))
  tokens)

(defun %cmd-save (host tokens)
  (let* ((drawing (cador-active-drawing host))
         (answer (and (stringp (first tokens)) (not (%command-name-p (first tokens)))
                      (pop tokens)))
         (path (if (and answer (plusp (length answer))) answer (%drawing-current-path drawing))))
    (cador-save-drawing host drawing path))
  tokens)

(defun %cmd-saveas (host tokens)
  (let* ((drawing (cador-active-drawing host))
         (format-row (and (stringp (first tokens))
                          (assoc (string-left-trim "_" (first tokens)) *saveas-format-answers*
                                 :test #'string-equal))))
    (when format-row (pop tokens))
    (let* ((answer (and (stringp (first tokens)) (not (%command-name-p (first tokens)))
                        (pop tokens)))
           (path (if (and answer (plusp (length answer))) answer (%drawing-current-path drawing))))
      (cador-save-drawing host drawing path
                          :format (second format-row) :version (third format-row))))
  tokens)

;;; DXFOUT: save the current drawing as DXF -- always DXF, whatever the
;;; default drawing format (SAVEFORMAT / CLAUTOLISPDEFAULTDRAWINGFORMAT) is.
;;; Aliasing DXFOUT to SAVEAS fell short here: SAVEAS with no format answer
;;; writes the default format, which can be DWG. The vendors prompt for a file
;;; name, then decimal places of accuracy / Entities / Binary / Version;
;;; clautolisp takes the file name (defaulting to <drawing>.dxf, so a .dwg is
;;; never overwritten), writes ASCII DXF -- binary DXF for the Binary answer --
;;; and consumes a single accuracy / Entities / Version answer (the writer's
;;; precision is fixed and the whole drawing is written; partial-entity export
;;; is not modelled).
(defun %dxf-destination (answer drawing)
  "The DXF file name DXFOUT writes: ANSWER when it is a file answer (its type
forced to dxf when it has none), else <drawing>.dxf."
  (flet ((as-dxf (p) (namestring (make-pathname :type "dxf" :defaults (pathname p)))))
    (if (and answer (plusp (length answer)))
        (if (pathname-type (pathname answer)) answer (as-dxf answer))
        (as-dxf (%drawing-current-path drawing)))))

(defun %cmd-dxfout (host tokens)
  (let* ((drawing (cador-active-drawing host))
         (answer (and (%file-answer-p (first tokens)) (pop tokens)))
         (path (%dxf-destination answer drawing))
         (format :dxf-ascii)
         (opt (first tokens)))
    (when (and (stringp opt) (not (%command-name-p opt)))
      (when (%command-option-p opt "b" "binary") (setf format :dxf-binary))
      (pop tokens))
    (cador-save-drawing host drawing path :format format))
  tokens)

;;; DXFIN: read a DXF file and MERGE its contents INTO the current drawing --
;;; unlike OPEN, which opens the file as a separate new document. Table
;;; records, block definitions and entities are reconciled by name (a record
;;; of the current drawing wins on a name clash); see
;;; clautolisp.drawing:merge-drawing-into. The file is read as DXF whatever its
;;; extension (ASCII or binary is auto-detected); an unreadable or non-DXF file
;;; merges nothing.
(defun %cmd-dxfin (host tokens)
  (let ((answer (and (%file-answer-p (first tokens)) (pop tokens))))
    (when answer
      (let ((source (ignore-errors
                     (clautolisp.drawing:read-drawing answer :format :dxf-ascii))))
        (when source
          (clautolisp.drawing:merge-drawing-into (cador-active-drawing host) source)))))
  tokens)

;;; WBLOCK / -WBLOCK: write a block definition or the entire drawing to a
;;; standalone DXF file. The vendors write DWG; clautolisp writes DXF (the DWG
;;; form waits on a faithful R2018 encoder -- deferred-dwg-roundtrip-fidelity).
;;; Command-line answers (the dialog is GUI-only): a file name, then a block
;;; source -- a block NAME writes that block's geometry as a new drawing (the
;;; block exploded into model space); "*" or RETURN writes the ENTIRE current
;;; drawing. Selecting objects (the vendors' "define new block from objects")
;;; is not modelled. The output name is forced to .dxf, and the current drawing
;;; is written as a COPY so WBLOCK never changes the current document's path.
(defun %cmd-wblock (host tokens)
  (let ((file (and (%file-answer-p (first tokens)) (pop tokens))))
    (when file
      (let* ((drawing (cador-active-drawing host))
             (source (and (stringp (first tokens)) (not (%command-name-p (first tokens)))
                          (pop tokens)))
             (path (%dxf-destination file drawing))
             (out (if (or (null source) (zerop (length source)) (string= source "*"))
                      (clautolisp.drawing:copy-drawing drawing)
                      (ignore-errors (clautolisp.drawing:block-to-drawing drawing source)))))
        (when out
          (ignore-errors (clautolisp.drawing:write-drawing out path :format :dxf-ascii))))))
  tokens)

;;; QSELECT: build a selection set by property filter and make it the implied
;;; (pickfirst) set, so (ssgetfirst) returns it and the next command operates on
;;; it. The vendors' QSELECT is a dialog with NO command-line form; clautolisp
;;; is headless, so it takes a small positional prompt sequence (a deviation):
;;;   QSELECT <type> [<property> <value>]
;;; <type> is an entity type (LINE, CIRCLE, ...) or "*" for any; <property> is
;;; Layer / Color / LType (else no property filter, and no value is consumed);
;;; <value> is matched (Color as an integer). The filter runs the shared ssget
;;; "_X" grammar over the whole drawing.
(defparameter *qselect-properties*
  '(("LAYER" . 8) ("COLOR" . 62) ("COLOUR" . 62) ("LTYPE" . 6) ("LINETYPE" . 6)
    ("NAME" . 2))
  "QSELECT property keyword -> DXF group code (headless prompt form).")

(defun %qselect-property-code (token)
  "The DXF group code a QSELECT property keyword names, or NIL for none."
  (and (stringp token)
       (cdr (assoc (string-left-trim "_" (string-upcase token)) *qselect-properties*
                   :test #'string=))))

(defun %qselect-filter (type code value)
  "An ssget filter list from a QSELECT object TYPE (\"*\" = any) and an optional
property (CODE . VALUE); group 62 (colour) coerces VALUE to an integer."
  (append (unless (or (null type) (string= type "*"))
            (list (cons 0 type)))
          (when (and code value)
            (list (cons code (if (eql code 62)
                                 (or (ignore-errors (parse-integer value)) value)
                                 value))))))

(defun %qselect-answer-p (token)
  "A positional QSELECT argument: any non-empty string. Unlike a file answer it
is NOT refused for naming a command -- an object type (LINE, CIRCLE) or a
property value legitimately coincides with a command name."
  (and (stringp token) (plusp (length token))))

(defun %qselect-option (token)
  "A trailing QSELECT apply-mode keyword -> :EXCLUDE / :INCLUDE / :APPEND /
:REPLACE, or NIL. The two axes of AutoCAD's Quick Select How-to-apply: include
the matches in a new set (default) or exclude them (select the complement), and
replace the current selection (default) or append to it."
  (and (stringp token)
       (let ((k (string-left-trim "_" (string-upcase token))))
         (cond ((member k '("EXCLUDE" "X") :test #'string=) :exclude)
               ((member k '("INCLUDE" "NEW") :test #'string=) :include)
               ((member k '("APPEND") :test #'string=) :append)
               ((member k '("REPLACE") :test #'string=) :replace)
               (t nil)))))

(defun %qselect-matched (host filter exclude)
  "The pickset AP of the graphical main-space entities matching FILTER, or -- when
EXCLUDE -- those NOT matching it (the complement, AutoCAD's Exclude-from-new-set).
NIL when none, and NIL for an exclude with no filter (nothing to exclude from)."
  (if exclude
      (and filter
           (%ss-select-by host nil
                          (lambda (h e) (declare (ignore h))
                            (not (entity-matches-filter-p e filter)))))
      (%ss-select-by host filter (constantly t))))

(defun %qselect-union (host ap)
  "Union the matched pickset AP (may be NIL) with the current pickfirst set, in
creation order and without duplicates, and return the combined pickset's ap (NIL
only when both are empty). The Append-to-current-set axis."
  (let* ((cur (cador-pickfirst host))
         (cur-members (and cur (pickset-members cur)))
         (new-members (and ap (pickset-members (ap->pickset host ap 'qselect))))
         (union (append cur-members
                        (remove-if (lambda (e) (member e cur-members)) new-members))))
    (and union (%ss-finish host (make-pickset :members union)))))

(defun %cmd-qselect (host tokens)
  (let ((type (and (%qselect-answer-p (first tokens)) (pop tokens))))
    (when type
      (let ((code (%qselect-property-code (first tokens))))
        (when code (pop tokens))                      ; consume a known property keyword
        (let ((value (and code (%qselect-answer-p (first tokens)) (pop tokens)))
              (exclude nil) (append nil))
          ;; trailing apply-mode options, any order
          (loop for opt = (%qselect-option (first tokens))
                while opt
                do (pop tokens)
                   (case opt
                     (:exclude (setf exclude t))
                     (:include (setf exclude nil))
                     (:append  (setf append t))
                     (:replace (setf append nil))))
          (let* ((filter (%qselect-filter type code value))
                 (ap (%qselect-matched host filter exclude))
                 (result (if append (%qselect-union host ap) ap)))
            (host-sssetfirst host result)
            (when (%cador-cmdecho-on-p host)
              (cador-console-write
               host (cador-prompt-output host)
               (format nil "~D object~:P selected.~%"
                       (if result (host-sslength host result) 0))
               :fresh-line t)))))))
  tokens)

(defun %yes-answer-p (token)
  (and (stringp token)
       (member (string-left-trim "_" token) '("Y" "YES" "O" "OUI") :test #'string-equal)))

(defun %close-document (host key tokens)
  "Close document KEY, answering \"Save changes?\" from TOKENS when it is
modified. Returns the remaining TOKENS."
  (let ((drawing (cdr (assoc key (cador-documents host) :test #'string=))))
    (when (and drawing (plusp (clautolisp.drawing:drawing-dbmod drawing))
               (stringp (first tokens)) (not (%command-name-p (first tokens))))
      (let ((answer (pop tokens)))
        (when (%yes-answer-p answer)
          (cond
            ((clautolisp.drawing:drawing-path drawing)
             (cador-save-drawing host drawing (namestring (clautolisp.drawing:drawing-path drawing))))
            ((%file-answer-p (first tokens))
             (cador-save-drawing host drawing (pop tokens)))))))
    (cador-close-document host key)
    tokens))

(defun %cmd-close (host tokens)
  (%close-document host (cador-active-document-key host) tokens))

(defun %cmd-closeall (host tokens)
  (dolist (key (mapcar #'car (cador-documents host)) tokens)
    (setf tokens (%close-document host key tokens))))

(define-cador-command "QSAVE" '%cmd-qsave)
(define-cador-command "SAVE" '%cmd-save)
(define-cador-command "SAVEAS" '%cmd-saveas)
(define-cador-command "CLOSE" '%cmd-close)
(define-cador-command "CLOSEALL" '%cmd-closeall)
(define-cador-command "NEW" '%cmd-new)
(define-cador-command "OPEN" '%cmd-open)
;; DXFOUT writes DXF unconditionally (a first-class command wins over the PGP
;; DXFOUT/DX alias to SAVEAS, which used the default drawing format).
(define-cador-command "DXFOUT" '%cmd-dxfout)
;; DXFIN merges a DXF file into the current drawing (OPEN would open it as a
;; new document); see %cmd-dxfin.
(define-cador-command "DXFIN" '%cmd-dxfin)
;; WBLOCK writes a block or the whole drawing to a standalone DXF; see %cmd-wblock.
(define-cador-command '("WBLOCK" "-WBLOCK") '%cmd-wblock)
;; QSELECT builds a selection set by property filter and makes it the implied
;; (pickfirst) set; see %cmd-qselect.
(define-cador-command "QSELECT" '%cmd-qselect)
(define-cador-command '("MENULOAD" "CUILOAD") '%cmd-menuload)
