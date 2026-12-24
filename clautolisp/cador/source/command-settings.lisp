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
                               (%cecolor-value (string-upcase (string-left-trim "_" token)))))))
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
    (dolist (name (%split-string-on #\, token) number)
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

(defun %cmd-purge (host tokens)
  "-PURGE: a kind or All, the names, and whether to ask for each: what is not used goes."
  (with-answers (tokens)
    (let* ((what (answer (lambda (token)
                           (cond ((%command-option-p token "a" "all") :all)
                                 ((%table-of-option token))
                                 ((%command-option-p token "ma" "materials" "mu" "multileader" "p" "plotstyles"
                                                     "sh" "shapes" "t" "textstyles" "m" "mlinestyles"
                                                     "ta" "tablestyles" "r" "regapps" "g" "groups" "de"
                                                     "detailviewstyles" "se" "sectionviewstyles")
                                  :other)
                                 ;; these ask nothing more
                                 ((%command-option-p token "z" "zero" "e" "empty" "o" "orphaned") :nothing)))))
           (names (and what (not (eq what :nothing))
                       (or (answer #'%text-token) "*")))
           (ask (and names (not (%note-input-end (first tokens))) tokens
                     (not (%command-option-p (pop tokens) "n" "no")))))
      (when (and names (not (eq what :other)) (not (%input-ended-early-p)))
        (%purge-tables host
                       (if (eq what :all) '(:block-record :layer :style :ltype :dimstyle) (list what))
                       (lambda (name)
                         (and (some (lambda (pattern) (simple-wildcard-match-p name pattern))
                                    (%split-string-on #\, names))
                              (or (not ask) (%command-option-p (pop tokens) "y" "yes"))))))))
  tokens)

;;; --- -STYLE -----------------------------------------------------------------------------

(defun %cmd-style (host tokens)
  "-STYLE: the name, the font files, the height, the width, the oblique angle in degrees, backwards,
upside down and, for a font of shapes, vertical. RETURN keeps what an existing style has."
  (with-answers (tokens)
    (flet ((text-of (token) (and (%text-token token) (plusp (length token)) token))
           (yes-no (token) (cond ((%command-option-p token "y" "yes") :yes)
                                 ((%command-option-p token "n" "no") :no))))
      (let* ((name (or (answer #'%answer-text) (%current-text-style host)))
             (record (cador-find-table-record host :style name))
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
(define-cador-command '("REGEN" "REGENALL" "REDRAW" "REDRAWALL" "GRAPHSCR" "TEXTSCR" "DIMREGEN") '%cmd-nothing)
(define-cador-command '("RENAME" "-RENAME") '%cmd-rename)
(define-cador-command '("PURGE" "-PURGE") '%cmd-purge)
(define-cador-command '("STYLE" "-STYLE") '%cmd-style)
