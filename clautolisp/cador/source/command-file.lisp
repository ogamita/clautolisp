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
    (when (and (not (%note-input-end path)) (stringp path) (plusp (length path)))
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
;;;   SAVEAS    -- a file format (DXF, or a release: 2018, 2013, 2010, 2007,
;;;                2004, 2000; RETURN: the one it has), for DXF the number of
;;;                decimals, then the file name (RETURN: the current one);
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

;;; Each waits for an answer that has not come yet, as BricsCAD V26 does (probe-save-commands.lsp).

(defun %saving-stopped-p (drawing path tokens)
  "Whether the answer after PATH, a file that is there and is not that of DRAWING, is No."
  (let ((own (clautolisp.drawing:drawing-path drawing)))
    (and (%replace-answer-p (first tokens)) (probe-file path)
         (not (and own (equal (probe-file path) (probe-file own))))
         (not (%yes-answer-p (first tokens))))))

(defun %replace-answer-p (token)
  (and (stringp token)
       (member (string-left-trim "_" (%international-word token)) '("Y" "YES" "N" "NO") :test #'string-equal)))

(defun %save-under-answer (host drawing tokens &rest options)
  "Save DRAWING in the file that TOKENS begin with, RETURN for its own; then may come the answer to whether a file that is
there is replaced. The rest of TOKENS; without a file, nothing is done."
  (unless (%note-input-end (first tokens))
    (let* ((answer (and (stringp (first tokens)) (not (%command-name-p (first tokens))) (pop tokens)))
           (path (if (and answer (plusp (length answer))) answer (%drawing-current-path drawing)))
           (there (probe-file path)))
      (unless (%saving-stopped-p drawing path tokens)
        (apply #'cador-save-drawing host drawing path options))
      (when (and there (%replace-answer-p (first tokens))) (pop tokens))))
  tokens)

(defun %cmd-qsave (host tokens)
  (let* ((drawing (cador-active-drawing host)) (path (clautolisp.drawing:drawing-path drawing)))
    (cond
      (path (cador-save-drawing host drawing (namestring path)))
      ((%note-input-end (first tokens)))
      ((%file-answer-p (first tokens)) (cador-save-drawing host drawing (pop tokens)))))
  tokens)

(defun %cmd-save (host tokens)
  (%save-under-answer host (cador-active-drawing host) tokens))

(defun %cmd-saveas (host tokens)
  (when (%note-input-end (first tokens)) (return-from %cmd-saveas tokens))
  (let* ((drawing (cador-active-drawing host))
         (row (%saveas-format (first tokens))) (format (second row)) (version (third row)))
    ;; RETURN keeps the format; a file given at once, without one, is accepted here
    (when (or row (equal "" (first tokens))) (pop tokens))
    (when (eq :dxf-ascii format)
      ;; Version and a release, then the number of decimals, which has no effect here
      (loop while (%command-option-p (first tokens) "v" "version")
            do (when (%note-input-end (second tokens)) (return-from %cmd-saveas (rest tokens)))
               (let ((release (%saveas-format (second tokens))))
                 (if release
                     (setf version (third release))
                     (%note-refused-input "the release ~A, for SAVEAS" (second tokens))))
               (setf tokens (cddr tokens)))
      (when (or (equal "" (first tokens))
                (let ((number (%command-token-number (first tokens)))) (and number (<= 0 number 16))))
        (pop tokens)))
    ;; a release is one of DWG, whatever file the drawing was in before
    (when (and version (null format) (clautolisp.drawing:find-drawing-codec :dwg)) (setf format :dwg))
    (%save-under-answer host drawing tokens :format format :version version)))

(defun %saveas-format (token)
  (and (stringp token) (assoc (string-left-trim "_" token) *saveas-format-answers* :test #'string-equal)))

(defun %yes-answer-p (token)
  (and (stringp token)
       (member (string-left-trim "_" (%international-word token)) '("Y" "YES" "O" "OUI") :test #'string-equal)))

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
  "CLOSE: a drawing with changes asks for the answer, and Yes for a file when it has none, before anything is done."
  (let ((drawing (cador-active-drawing host)))
    (when (and (plusp (clautolisp.drawing:drawing-dbmod drawing))
               (or (%note-input-end (first tokens))
                   (and (%yes-answer-p (first tokens)) (null (clautolisp.drawing:drawing-path drawing))
                        (%note-input-end (second tokens)))))
      (return-from %cmd-close tokens)))
  (%close-document host (cador-active-document-key host) tokens))

(defun %cmd-closeall (host tokens)
  (dolist (key (mapcar #'car (cador-documents host)) tokens)
    (setf tokens (%close-document host key tokens))))

;;; --- QUIT, and the commands that load what cannot be loaded here -------------------------------------------------------

(defun %quit-answer-text (answer)
  "ANSWER as a plain CL string, or NIL. A COMMAND token is already a CL string;
host-getkword / host-getstring return an AutoLISP string; NIL (RETURN / EOF)
stays NIL."
  (typecase answer
    (null nil)
    (string answer)
    (clautolisp.autolisp-runtime:autolisp-string
     (clautolisp.autolisp-runtime:autolisp-string-value answer))
    (t (princ-to-string answer))))

(defun %quit-cancel-answer-p (text)
  "TEXT (a CL string or NIL) answers the save prompt with Cancel -- or is no
answer at all (RETURN / EOF in a batch with no more input) -- so the QUIT is
aborted and nothing is saved or ended."
  (or (null text)
      (member (string-left-trim "_" (%international-word text))
              '("C" "CANCEL" "A" "ANNULER") :test #'string-equal)))

(defun %quit-drawing-label (drawing)
  "A short name for DRAWING in the save prompt: its file name, or a generic word."
  (let ((path (clautolisp.drawing:drawing-path drawing)))
    (if path (file-namestring path) "the drawing")))

(defun %quit-ask-disposition (host drawing)
  "Prompt \"Save changes to NAME? [Yes/No/Cancel]\" for DRAWING. A keyword read:
under CMDDIA (the default) with a GUI driver it surfaces as the save dialog; on a
TTY it prompts; in a batch with no input it reads EOF. Returns the keyword as a
CL string, or NIL."
  (host-initget host 0 (list "Yes" "No" "Cancel"))
  (%quit-answer-text
   (host-getkword host (format nil "Save changes to ~A? [Yes/No/Cancel] "
                               (%quit-drawing-label drawing)))))

(defun %quit-ask-save-path (host)
  "Prompt \"Save drawing as:\" for an untitled drawing the user chose to save. A
file read (*CADOR-READ-FILE*): under FILEDIA with a GUI driver it surfaces as a
file dialog. Returns the path as a CL string, or NIL."
  (let ((*cador-read-file* t))
    (%quit-answer-text (host-getstring host "Save drawing as: "))))

(defun %cmd-quit (host tokens)
  "QUIT and EXIT: ends the program as (quit) does. Each changed drawing asks whether to save the changes, and Yes for a file
when it has none; Yes and No both end the program (issue alfe-cad-quit-saves-modified-drawing), Cancel does not. The save
disposition (and the save-as path of an untitled drawing) is taken from the next COMMAND token when one was supplied, and
otherwise PROMPTED -- a keyword read for the disposition and a file read for the path, which a GUI host surfaces as the
save dialog / file dialog (CMDDIA / FILEDIA), a TTY prompts, and a batch with no more input reads as EOF (= abort, the
former return-early behaviour). Nothing is saved or ended until every answer is in."
  (let ((savings '()) (aborted nil))
    (block decide
      (dolist (entry (cador-documents host))
        (let ((drawing (cdr entry)))
          (when (plusp (clautolisp.drawing:drawing-dbmod drawing))
            (let* ((from-token (and tokens (not (%note-input-end (first tokens)))))
                   (text (%quit-answer-text (if from-token (pop tokens)
                                                (%quit-ask-disposition host drawing)))))
              ;; TEMP DIAGNOSTIC (deferred-cadgui-quit-save-reprompt): the cadgui
              ;; log captures *error-output*, so this reveals the exact disposition
              ;; and save-as path round-tripping from the GUI dialogs. Remove once
              ;; the bare-QUIT save-as path is fixed.
              (format *error-output* "~&[cadgui-quit] dbmod drawing; disposition=~S~%" text)
              (cond ((%quit-cancel-answer-p text) (setf aborted t) (return-from decide))
                    ((%yes-answer-p text)
                     (let ((path (clautolisp.drawing:drawing-path drawing)))
                       (unless path
                         (let ((path-token (and tokens (not (%note-input-end (first tokens))))))
                           (setf path (if path-token (pop tokens) (%quit-ask-save-path host))))
                         (format *error-output* "~&[cadgui-quit] untitled save-as path=~S~%" path)
                         (when (or (null path) (equal path ""))
                           (setf aborted t) (return-from decide)))
                       (push (cons drawing (namestring path)) savings)))
                    ;; No: discard this drawing's changes -- the program still ends.
                    ))))))
    (format *error-output* "~&[cadgui-quit] aborted=~S savings=~D~%" aborted (length savings))
    (unless aborted
      (loop for (drawing . path) in (reverse savings)
            do (format *error-output* "~&[cadgui-quit] saving to ~S~%" path)
               (cador-save-drawing host drawing path)
               (format *error-output* "~&[cadgui-quit] saved; drawing-path now ~S dbmod ~S~%"
                       (clautolisp.drawing:drawing-path drawing) (clautolisp.drawing:drawing-dbmod drawing)))
      ;; A GUI host (cadgui) installs CADOR-EXIT-HOOK so QUIT / EXIT routes to it rather
      ;; than ending the process: once the save decisions are resolved, hand control to
      ;; the hook (host + save disposition, NIL for now) INSTEAD of the AutoLISP QUIT
      ;; builtin. A headless / standalone host (no hook) ends the program as before.
      (let ((hook (cador-exit-hook host)))
        (if hook
            (funcall hook host nil)
            (clautolisp.autolisp-runtime:call-autolisp-function
             (clautolisp.autolisp-runtime:autolisp-symbol-function
              (clautolisp.autolisp-runtime:intern-autolisp-symbol "QUIT")))))))
  tokens)

(defun %unavailable-file-command (what)
  "A command that takes the name of a file or a group, for which it can do nothing here."
  (lambda (host tokens)
    (declare (ignore host))
    (unless (or (null tokens) (%note-input-end (first tokens)))
      (let ((name (pop tokens)))
        (when (and (%text-token name) (string/= name ""))
          (%say what name))))
    tokens))

(define-cador-command '("QUIT" "EXIT") '%cmd-quit)
(define-cador-command "WCLOSE" '%cmd-close)
(define-cador-command "NETLOAD" (%unavailable-file-command "~A, a .NET assembly, which clautolisp cannot load"))
(define-cador-command "VSLIDE" (%unavailable-file-command "~A, a slide, which clautolisp does not show"))
(define-cador-command '("CUIUNLOAD" "MENUUNLOAD")
    (%unavailable-file-command "~A, a customisation group: the files of clautolisp have none"))
(define-cador-command "QSAVE" '%cmd-qsave)
(define-cador-command "SAVE" '%cmd-save)
(define-cador-command "SAVEAS" '%cmd-saveas)
(define-cador-command "CLOSE" '%cmd-close)
(define-cador-command "CLOSEALL" '%cmd-closeall)
(define-cador-command "NEW" '%cmd-new)
(define-cador-command "OPEN" '%cmd-open)
(define-cador-command '("MENULOAD" "CUILOAD") '%cmd-menuload)
