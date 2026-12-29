(in-package #:clautolisp.cador)

;;;; The small commands: COLOR, SETVAR and the names of the system variables, ELEV, LIMITS, BASE, SNAP,
;;;; GRID, ORTHO, OSNAP, REGEN and REDRAW, -RENAME, -PURGE, -STYLE. As BricsCAD V26 answered on
;;;; 2026-12-24 (probes/sunset/probe-everyday-commands.lsp and -2). A value that is refused is asked again.

(defmacro with-answers ((tokens) &body body)
  "Run BODY, where (ANSWER READER) is what the function READER makes of the first of TOKENS that it
takes, or NIL after a RETURN or without any."
  `(flet ((answer (reader)
            (multiple-value-bind (value rest) (%take-layer-value ,tokens reader nil)
              (setf ,tokens rest)
              value)))
     ,@body))

(defun %input-ended-early-p ()
  "Whether the running command looked for input after the last token."
  (and *command-run* (run-wants-more *command-run*)))

(defun %answer-text (token) (and (%plain-string-token token) token))

(defun %cmd-color (host tokens)
  "COLOR / -COLOR: an index, a name, BYLAYER, BYBLOCK, or Truecolor and red,green,blue."
  (with-answers (tokens)
    (if (%command-option-p (first tokens) "t" "truecolor")
        (progn (pop tokens)
               (let ((true (answer (lambda (token) (and (%layer-true-color-number token) token)))))
                 (when true (host-setvar host "CECOLOR" (concatenate 'string "RGB:" true)))))
        (let ((color (answer (lambda (token)
                               (let ((color (string-upcase (%value-word token))) (*command-in-words* nil))
                                 (%cecolor-value color))))))
          (when color (host-setvar host "CECOLOR" color)))))
  tokens)

;;; --- System variables -------------------------------------------------------------------

(defun %sysvar-of-token (kind token)
  "What the prompt of a system variable of KIND makes of TOKEN, or NIL."
  (case kind
    ((:integer :short)
     (cond ((%command-option-p token "on") 1)
           ((%command-option-p token "off") 0)
           (t (let ((number (%command-token-number token)))
                (and number (= number (floor number)) (floor number))))))
    (:real (%command-token-number token))
    (:string (if (string= token ".") "" token))
    (t (let ((point (%command-token-point token)))
         (and point (stringp token) (if (= 1 (count #\, token)) (%pt2 point) point))))))

(defun %take-sysvar-value (host name tokens)
  (let ((kind (sysvar-cell-kind (cador-sysvar host name))))
    (with-answers (tokens)
      (answer (lambda (token)
                (let ((value (%sysvar-of-token kind token)))
                  (and value
                       (handler-case (progn (host-setvar host name value) t)
                         (error () nil)))))))
    tokens))

(defun %sysvar-command (host name)
  "The function of the command that has the NAME of a system variable, which sets it; or NIL."
  (let ((cell (and name (ignore-errors (cador-sysvar host name)))))
    (and cell (not (sysvar-cell-read-only-p cell))
         (lambda (host tokens) (%take-sysvar-value host name tokens)))))

(defun %cmd-setvar (host tokens)
  "SETVAR: a name and a value. An unknown name ends it."
  (cond ((or (null tokens) (%note-input-end (first tokens))) tokens)
        ((equal (first tokens) "") (rest tokens))
        ((not (%text-token (first tokens))) (rest tokens))
        ((equal (first tokens) "?")
         (when (%text-token (second tokens)) (funcall '%list-variables host (second tokens)))
         (cddr tokens))
        (t (let ((name (string-upcase (string-left-trim "_" (pop tokens)))))
             (if (ignore-errors (cador-sysvar host name))
                 (%take-sysvar-value host name tokens)
                 (rest tokens))))))

(defun %cmd-elev (host tokens)
  "ELEV: the elevation, then the thickness."
  (dolist (name '("ELEVATION" "THICKNESS") tokens)
    (setf tokens (%take-sysvar-value host name tokens))))

(defun %cmd-limits (host tokens)
  "LIMITS: ON, OFF, or the lower left and the upper right corners."
  (let ((on (%command-option-p (first tokens) "on")))
    (if (or on (%command-option-p (first tokens) "off"))
        (progn (host-setvar host "LIMCHECK" (if on 1 0)) (rest tokens))
        (dolist (name '("LIMMIN" "LIMMAX") tokens)
          (with-answers (tokens)
            (let ((point (answer #'%command-token-point)))
              (when point (host-setvar host name (%pt2 point)))))))))

(defun %cmd-base (host tokens)
  (with-answers (tokens)
    (let ((point (answer #'%command-token-point)))
      (when point (host-setvar host "INSBASE" point))))
  tokens)

(defun %cmd-switch (host tokens mode unit)
  "ON or OFF for the variable MODE, or a distance for UNIT."
  (with-answers (tokens)
    (let ((value (answer (lambda (token)
                           (cond ((%command-option-p token "on") :on)
                                 ((%command-option-p token "off") :off)
                                 (unit (%command-token-number token)))))))
      (when value
        (when (realp value) (host-setvar host unit (list value value)))
        (host-setvar host mode (if (eq value :off) 0 1)))))
  tokens)

(defun %cmd-snap (host tokens) (%cmd-switch host tokens "SNAPMODE" "SNAPUNIT"))
(defun %cmd-grid (host tokens) (%cmd-switch host tokens "GRIDMODE" "GRIDUNIT"))
(defun %cmd-ortho (host tokens) (%cmd-switch host tokens "ORTHOMODE" nil))

(defparameter *object-snap-bits*
  '(("NONE" . 0) ("OFF" . 0) ("ENDPOINT" . 1) ("MIDPOINT" . 2) ("CENTER" . 4) ("NODE" . 8) ("QUADRANT" . 16)
    ("INTERSECTION" . 32) ("INSERTION" . 64) ("PERPENDICULAR" . 128) ("TANGENT" . 256) ("NEAREST" . 512)
    ("GCENTER" . 1024) ("APPARENT" . 2048) ("APPINT" . 2048) ("EXTENSION" . 4096) ("PARALLEL" . 8192)))

(defun %object-snap-number (token)
  "The value of OSMODE for the list of object snaps TOKEN, or NIL."
  (let ((number 0))
    (dolist (name (%split-string-on #\, (if *command-in-words* (funcall '%international-snaps token) token)) number)
      (let* ((name (string-upcase (string-left-trim "_" (string-trim " " name))))
             (entry (and (<= 3 (length name))
                         (find-if (lambda (entry)
                                    (let ((end (mismatch name (car entry))))
                                      (or (null end) (= end (length name)))))
                                  *object-snap-bits*))))
        (unless entry (return nil))
        (setf number (logior number (cdr entry)))))))

(defun %cmd-osnap (host tokens)
  (with-answers (tokens)
    (let ((number (answer #'%object-snap-number)))
      (when number (host-setvar host "OSMODE" number))))
  tokens)

(defun %cmd-nothing (host tokens)
  "REGEN, REDRAW and others: nothing to do here, and nothing asked."
  (declare (ignore host))
  tokens)

;;; --- -RENAME and -PURGE -------------------------------------------------------------------

(defun %table-of-option (token)
  "The table that an option of -RENAME or -PURGE names, or NIL."
  (cond ((%command-option-p token "b" "block" "blocks") :block-record)
        ((%command-option-p token "d" "dimstyle" "dimstyles") :dimstyle)
        ((%command-option-p token "la" "layer" "layers") :layer)
        ((%command-option-p token "lt" "ltype" "ltypes" "linetype" "linetypes") :ltype)
        ((%command-option-p token "s" "style" "st" "styles") :style)
        ((%command-option-p token "u" "ucs") :ucs)
        ((%command-option-p token "v" "vi" "view") :view)
        ((%command-option-p token "vp" "vport") :vport)))

(defun %named-object (host kind name)
  (case kind
    (:block-record (%block-object host name))
    (:layer (%layer-object host name))
    (:style (%textstyle-object host name))
    (:ltype (%linetype-object host name))
    (:dimstyle (%dimstyle-object host name))
    (t (%record-object host kind name))))

(defun %cmd-rename (host tokens)
  "-RENAME: a kind, the name, the new one. A new name that is taken or not valid changes nothing; AutoCAD
asks for another one."
  (with-answers (tokens)
    (let* ((kind (answer #'%table-of-option))
           (old (and kind (answer (lambda (token)
                                    (let ((record (cador-find-table-record host kind token)))
                                      (and record (symbol-table-record-name record)))))))
           (new (and old (answer (lambda (token)
                                   (let ((text (%answer-text token)))
                                     (when (and text (%bricscad-p)) (setf text (string-trim " " text)))
                                     (cond ((null text) nil)
                                           ((and (eq (%current-product) :autocad)
                                                 (cador-find-table-record host kind text)
                                                 (not (string-equal text old)))
                                            (%note-refused-input "~A, a new name for ~A" text old)
                                            nil)
                                           (t text))))))))
      (when new
        (handler-case (let ((*command-renames-p* t))
                        (host-vlax-put-property host (com-object->vla (%named-object host kind old))
                                              "Name" (%al-string new)))
          (error () (%note-refused-input "~A, a new name for ~A" new old))))))
  tokens)

;;; What -PURGE drops beside the records of the tables: probes/sunset/probe-more-commands-4.lsp and -5.lsp.

(defun %erase-entities-if (host predicate)
  "Erase the entities of the model and of the layouts that PREDICATE takes; those in blocks stay."
  (dolist (entity (%selectable-entities host))
    (when (funcall predicate host entity) (%entity-delete host entity))))

(defun %no-length-p (host entity)
  "Whether ENTITY is a line or another curve without a length; a POINT is none."
  (and (member (entity-handle-kind entity) '(:line :lwpolyline :polyline :arc))
       (case (entity-handle-kind entity)
         (:arc (equalp (%entity-group-value entity 50) (%entity-group-value entity 51)))
         (t (let ((box (%entity-bounding-box host entity)))
              (and box (equal (first box) (second box))))))))

(defun %empty-text-p (host entity)
  (declare (ignore host))
  (and (member (entity-handle-kind entity) '(:text :mtext))
       (every (lambda (part) (string= "" (string-trim " " (or (%com-string part) ""))))
              (append (%entity-groups entity 3) (%entity-groups entity 1)))))

(defun %dimension-block-name-p (name)
  (and (< 2 (length name)) (string-equal "*D" name :end2 2) (every #'digit-char-p (subseq name 2))))

(defun %purge-dimension-blocks (host)
  "Drop the anonymous blocks of dimensions that are erased."
  (let ((used (%names-in-use host)))
    (dolist (name (%block-names host))
      (when (and (%dimension-block-name-p name)
                 (not (gethash (cons :block (string-upcase name)) used)))
        (%block-delete host (%block-object host name))))))

(defun %purge-dictionary (host key wanted-p used-p)
  "Take from the dictionary KEY the entries that WANTED-P takes by their name and USED-P, called with the name and the
handle, does not."
  (let* ((root (clautolisp.drawing:drawing-root-dictionary-handle (cador-active-drawing host)))
         (dictionary (and root (cdr (assoc key (%dictionary-entries host root) :test #'string-equal)))))
    (loop for (name . handle) in (and dictionary (%dictionary-entries host dictionary))
          unless (or (funcall used-p name handle) (string-equal name "Standard") (not (funcall wanted-p name)))
            do (%erase-dictionary-object host handle))))

(defun %multiline-styles-in-use (host)
  (let ((names (list (or (%com-string (%sysvar-value host "CMLSTYLE" "Standard")) "Standard"))))
    (clautolisp.drawing:map-entities (lambda (entity)
                                       (when (and (eq :mline (entity-handle-kind entity)) (not (entity-handle-deleted-p entity)))
                                         (push (or (%com-string (%entity-group-value entity 2)) "") names)))
                                     (cador-active-drawing host))
    names))

(defun %purge-applications (host wanted-p)
  "Drop the names of applications without extended data. ACAD stays."
  (let ((used (list "ACAD")))
    (flet ((note (data)
             (dolist (pair data)
               (when (and (consp pair) (eql -3 (car pair)))
                 (dolist (application (cdr pair))
                   (when (consp application) (push (%com-string (car application)) used)))))))
      (clautolisp.drawing:map-entities (lambda (entity) (note (entity-handle-data entity))) (cador-active-drawing host))
      (dolist (kind '(:layer :style :ltype :dimstyle :block-record :view :ucs :vport))
        (dolist (name (%record-names host kind))
          (note (symbol-table-record-data (cador-find-table-record host kind name))))))
    (dolist (name (%record-names host :appid))
      (unless (or (member name used :test #'equalp) (not (funcall wanted-p name)))
        (remhash name (cador-table host :appid))))))

;;; The dictionaries of styles: the option, what is always there and the variable that names the current one. Measured on
;;; BricsCAD V26: probes/sunset/probe-more-commands-26.lsp.

(defparameter *purged-dictionaries*
  '((:materials "ACAD_MATERIAL" ("ByBlock" "ByLayer" "Global") "CMATERIAL")
    (:tablestyles "ACAD_TABLESTYLE" ("Standard") "CTABLESTYLE")
    (:mleaderstyles "ACAD_MLEADERSTYLE" ("Standard") "CMLEADERSTYLE")
    (:visualstyles "ACAD_VISUALSTYLE"
     ("2dWireframe" "Basic" "Brighten" "ColorChange" "Conceptual" "Dim" "EdgeColorOff" "Facepattern" "Flat"
      "FlatWithEdges" "Gouraud" "GouraudWithEdges" "Hidden" "JitterOff" "Linepattern" "Modeling" "OverhangOff"
      "Realistic" "Shaded" "Shaded with edges" "Shades of Gray" "Sketchy" "Thicken" "Wireframe" "X-Ray")
     nil)))

(defun %objects-in-use (host)
  "The handles that entities, objects and records name in the groups 340 to 349, in a table."
  (let ((used (make-hash-table :test #'equalp)))
    (flet ((note (data)
             (dolist (pair data)
               (when (and (consp pair) (integerp (car pair)) (<= 340 (car pair) 349) (atom (cdr pair)))
                 (setf (gethash (princ-to-string (cdr pair)) used) t)))))
      (clautolisp.drawing:map-entities
       (lambda (entity) (unless (entity-handle-deleted-p entity) (note (entity-handle-data entity))))
       (cador-active-drawing host))
      (dolist (kind '(:layer :ltype :dimstyle :view :vport))
        (dolist (name (%record-names host kind))
          (note (symbol-table-record-data (cador-find-table-record host kind name))))))
    used))

(defun %purge-styles (host kind wanted-p)
  "Drop from the dictionary of the styles KIND those that nothing uses."
  (destructuring-bind (key always variable) (rest (assoc kind *purged-dictionaries*))
    (let ((used (%objects-in-use host))
          (current (and variable (%com-string (%sysvar-value host variable "")))))
      (%purge-dictionary host key wanted-p
                         (lambda (name handle)
                           (or (member name always :test #'string-equal)
                               ;; AutoCAD 2022 keeps every visual style (probe-autocad-leftovers.lsp)
                               (and (eq kind :visualstyles)
                                    (progn (%report-edit-option "a visual style that nothing uses, for -PURGE" "it stays" "it goes")
                                           (not (%command-bricscad-p))))
                               (equalp name current)
                               (gethash (princ-to-string handle) used)))))))

(defun %purge-shapes (host)
  "Drop the files of shapes that no linetype uses, when there is no SHAPE."
  (let ((used (%objects-in-use host)) (shape-p nil))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (eq :shape (entity-handle-kind entity)) (setf shape-p t)))
    (unless shape-p
      (let ((table (cador-table host :style)))
        (loop for key in (loop for key being the hash-keys of table collect key)
              for record = (gethash key table)
              when (and (logtest 1 (or (cdr (assoc 70 (symbol-table-record-data record))) 0))
                        (not (gethash (princ-to-string (symbol-table-record-id record)) used)))
                do (remhash key table))))))

(defun %cmd-purge (host tokens)
  "-PURGE: a kind or All, the names, and whether to ask for each: what is not used goes."
  (with-answers (tokens)
    (let* ((what (answer (lambda (token)
                           (cond ((%command-option-p token "a" "all") :all)
                                 ((%command-option-p token "ma" "materials") :materials)
                                 ((%command-option-p token "ta" "tablestyles") :tablestyles)
                                 ((%command-option-p token "mu" "multileaderstyles") :mleaderstyles)
                                 ((%command-option-p token "v" "visualstyles") :visualstyles)
                                 ((%command-option-p token "sh" "shapes") :shapes)
                                 ((%command-option-p token "t" "textstyles") :style)
                                 ((%table-of-option token))
                                 ((%command-option-p token "g" "groups") :groups)
                                 ((%command-option-p token "m" "mlinestyles") :mlinestyles)
                                 ((%command-option-p token "r" "regapps") :regapps)
                                 ((%command-option-p token "p" "plotstyles" "de" "detailviewstyles"
                                                     "se" "sectionviewstyles")
                                  :other)
                                 ;; these ask nothing more
                                 ((%command-option-p token "z" "zero") :zero)
                                 ((%command-option-p token "e" "empty") :empty)
                                 ((%command-option-p token "o" "orphaned") :nothing)))))
           (names (and what (not (member what '(:nothing :zero :empty)))
                       (or (answer #'%text-token) "*")))
           (ask (and names (not (%note-input-end (first tokens))) tokens
                     (not (%command-option-p (pop tokens) "n" "no")))))
      (case what
        (:zero (%erase-entities-if host #'%no-length-p))
        (:empty (%erase-entities-if host #'%empty-text-p))
        (:all (unless (%input-ended-early-p)
                (%erase-entities-if host (lambda (host entity)
                                           (or (%no-length-p host entity) (%empty-text-p host entity)))))))
      (when (and names (not (eq what :other)) (not (%input-ended-early-p)))
        (flet ((wanted-p (name)
                 (and (some (lambda (pattern) (simple-wildcard-match-p name pattern))
                            (%split-string-on #\, names))
                      (or (not ask) (%command-option-p (pop tokens) "y" "yes")))))
          (when (eq what :block-record)
            (%report-edit-option "Blocks of -PURGE" "the blocks of erased dimensions go too" "they stay"))
          (when (or (eq what :all) (and (eq what :block-record) (not (%command-bricscad-p))))
            (%purge-dimension-blocks host))
          (when (member what '(:all :groups))
            (%purge-dictionary host "ACAD_GROUP" #'wanted-p
                               (lambda (name handle) (declare (ignore name)) (%group-entities host handle))))
          (when (member what '(:all :mlinestyles))
            (let ((used (%multiline-styles-in-use host)))
              (%purge-dictionary host "ACAD_MLINESTYLE" #'wanted-p
                                 (lambda (name handle)
                                   (declare (ignore handle))
                                   (member name used :test #'string-equal)))))
          ;; All leaves the applications
          (when (eq what :regapps) (%purge-applications host #'wanted-p))
          (unless (or (member what '(:groups :mlinestyles :regapps :shapes)) (assoc what *purged-dictionaries*))
            (%purge-tables host
                           (if (eq what :all) '(:block-record :layer :style :ltype :dimstyle) (list what))
                           (lambda (name)
                             (and (not (and (eq what :block-record) (%command-bricscad-p) (%dimension-block-name-p name)))
                                  (wanted-p name)))
                           ;; who is asked for each is not asked again for what has become free
                           :once ask))
          (when (member what '(:all :shapes)) (when (or (eq what :all) (wanted-p "")) (%purge-shapes host)))
          (loop for (kind) in *purged-dictionaries*
                when (member what (list :all kind)) do (%purge-styles host kind #'wanted-p))))))
  tokens)

;;; --- -STYLE -----------------------------------------------------------------------------

(defun %cmd-style (host tokens)
  "-STYLE: the name, the font files, the height, the width, the oblique angle in degrees, backwards,
upside down and, for a font of shapes, vertical. RETURN keeps what an existing style has. ? and names list styles."
  (when (equal (first tokens) "?")
    (when (%text-token (second tokens)) (funcall '%list-text-styles host (second tokens)))
    (return-from %cmd-style (cddr tokens)))
  (with-answers (tokens)
    (flet ((text-of (token) (and (%text-token token) (plusp (length token)) token))
           (yes-no (token) (cond ((%command-option-p token "y" "yes") :yes)
                                 ((%command-option-p token "n" "no") :no))))
      (let* ((name (or (answer #'%answer-text) (%current-text-style host)))
             (record (cador-find-table-record host :style name))
             (name (or (and record name) (%name-for-command name) (return-from %cmd-style nil)))
             (old (and record (symbol-table-record-data record)))
             (fonts (%split-string-on #\, (or (answer #'text-of) (cdr (assoc 3 old)) "txt")))
             (height (answer (lambda (token) (let ((n (%command-token-number token))) (and n (<= 0 n) n)))))
             (width (answer (lambda (token) (let ((n (%command-token-number token))) (and n (< 0 n) n)))))
             (oblique (answer (lambda (token)
                                (let ((n (%command-token-number token))) (and n (<= -85 n 85) n)))))
             (backwards (answer #'yes-no)) (upside-down (answer #'yes-no))
             (vertical (and (not (search ".tt" (string-downcase (first fonts)))) (answer #'yes-no))))
        (flet ((flag (answer bit old) (if (if answer (eq answer :yes) (logtest bit old)) bit 0))
               (old (code default) (or (cdr (assoc code old)) default)))
          (let ((groups (list (cons 70 (logior (logandc2 (old 70 0) 4) (flag vertical 4 (old 70 0))))
                              (cons 40 (or height (old 40 0.0d0)))
                              (cons 41 (or width (old 41 1.0d0)))
                              (cons 50 (if oblique (* oblique (/ pi 180)) (old 50 0.0d0)))
                              (cons 71 (logior (flag backwards 2 (old 71 0)) (flag upside-down 4 (old 71 0))))
                              (cons 42 (old 42 (%num (%sysvar-value host "TEXTSIZE" 2.5d0))))
                              (cons 3 (first fonts))
                              (cons 4 (or (second fonts) (old 4 ""))))))
            (unless (%input-ended-early-p)
              (if record
                  (loop for (code . value) in groups do (%set-table-record-group host :style name code value))
                  (cador-add-table-record
                   host (make-symbol-table-record :kind :style :name name
                                                  :data (list* (cons 0 "STYLE") (cons 2 name) groups))))
              (cador-set-sysvar host "TEXTSTYLE" name)))))))
  tokens)

(define-cador-command '("COLOR" "-COLOR") '%cmd-color)
(define-cador-command "SETVAR" '%cmd-setvar)
(define-cador-command "ELEV" '%cmd-elev)
(define-cador-command "LIMITS" '%cmd-limits)
(define-cador-command "BASE" '%cmd-base)
(define-cador-command "SNAP" '%cmd-snap)
(define-cador-command "GRID" '%cmd-grid)
(define-cador-command "ORTHO" '%cmd-ortho)
(define-cador-command '("OSNAP" "-OSNAP") '%cmd-osnap)
(define-cador-command '("REDRAW" "REDRAWALL" "GRAPHSCR" "TEXTSCR") '%cmd-nothing)
(define-cador-command '("RENAME" "-RENAME") '%cmd-rename)
(define-cador-command '("PURGE" "-PURGE") '%cmd-purge)
(define-cador-command '("STYLE" "-STYLE") '%cmd-style)
