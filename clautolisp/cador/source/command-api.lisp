(in-package #:clautolisp.cador)

;;;; Command-dispatch HAL methods on cador
;;;; (deferred-command-special-form issue).
;;;;
;;;; cador's semantics of an AutoLISP (command ...) call:
;;;;
;;;;   * the normalized token-string list the runtime routed here is
;;;;     recorded on the host's COMMAND-LOG (newest first, matching
;;;;     the DISPLAY-LOG convention),
;;;;   * a human-readable one-line echo is written to PROMPT-OUTPUT,
;;;;     so an interactive REPL shows that the command was "typed",
;;;;   * and — since the SCHMS corpus DRAWS through the command
;;;;     channel (its block factories run ._LINE / ._TEXT / ._DONUT /
;;;;     ._SOLID and then clone entlast..entnext into a block pair) —
;;;;     a small COMMAND ENGINE executes the model-only drawing and
;;;;     editing commands the corpus uses: LINE, CIRCLE, TEXT, DONUT,
;;;;     SOLID, ERASE, MOVE, COPY (see %EXECUTE-COMMAND-TOKENS
;;;;     below). Anything else stays record-only, and malformed input
;;;;     degrades to record-only — the engine never signals.
;;;;
;;;; The call returns nil — the documented COMMAND return-value rule.
;;;; Tests and the CLAL-COMMAND-LOG extension read the log back
;;;; oldest-first through HOST-COMMAND-LOG.

(defun render-command-token (token)
  "Echo spelling for TOKEN: the RETURN token \"\" prints as <RETURN>,
the PAUSE token \"\\\\\" as <PAUSE>, a non-string token (a live
selection set) as its printed form, anything else verbatim."
  (cond
    ((not (stringp token)) (princ-to-string token))
    ((string= token "")   "<RETURN>")
    ((string= token "\\") "<PAUSE>")
    (t token)))

(defun %cador-cmdecho-on-p (host)
  "True unless CMDECHO is 0. CMDECHO governs whether (command ...) echoes
the command line to the prompt output — its documented coupling (spec
§CMDECHO, whose Read/Written-By list names the command engine). An
absent or non-integer cell is treated as ON (the vendor default of 1),
so a host that never sets CMDECHO keeps echoing. system-variables.issue
'Coupling'."
  (let ((cell (ignore-errors (cador-sysvar host "CMDECHO"))))
    (or (null cell)
        (not (eql (sysvar-cell-value cell) 0)))))

(defmethod host-command ((host cador) arguments)
  ;; D1 §13.5 park point, now live for LINE (cadgui-3 deliverable 1):
  ;; %cmd-line reads its remaining points through read-prompt-line /
  ;; %cador-maybe-park-read when its argument tokens run out without a
  ;; terminator, so (command "_LINE" p1 p2) stays active and prompts for
  ;; the next point exactly as the vendors do. The other %cmd-* still
  ;; consume only their token arguments and degrade to record-only on
  ;; missing data; they route through the same seam when they grow the
  ;; same prompting behaviour.
  (push arguments (cador-command-log host))
  ;; The command log is always recorded (so CLAL-COMMAND-LOG and tests
  ;; can see what was "typed"); only the human-readable echo obeys
  ;; CMDECHO, matching AutoCAD where CMDECHO=0 silences the prompt echo
  ;; without disabling the command itself.
  (let ((sink (cador-prompt-output host)))
    (when (%cador-cmdecho-on-p host)
      (cador-console-write
       host sink
       (if arguments
           (format nil "Command:~{ ~A~}~%"
                   (mapcar #'render-command-token arguments))
           ;; (command) with no arguments — the vendor-documented
           ;; "cancel the current command" call.
           (format nil "Command: *Cancel*~%"))
       :fresh-line t)))
  ;; Run the command with associative-dimension recompute DEFERRED to a single
  ;; post-commit flush: the transform commands (MOVE / ROTATE / SCALE / STRETCH / ...)
  ;; notify cador-notify-entities-modified as they mutate, but the radius / diameter /
  ;; arc families rebuild their *D block destructively and must not regen mid-command.
  ;; with-deferred-object-modifications collects the dirty handles and regenerates once,
  ;; after the whole command has committed (deferred-cadgui-dimension-associativity-followups
  ;; item 1). The point families, which regen in place, are safe either way.
  (with-deferred-object-modifications (host)
    (%execute-command-tokens host arguments))
  nil)

;;; --- The drawing-command engine ----------------------------------
;;;
;;; Executes the model-only drawing commands the SCHMS corpus routes
;;; through (command ...): LINE, CIRCLE, TEXT (with the _Justify
;;; option), DONUT and SOLID. Entities land in model space on the
;;; current layer, through the same %HOST-ADD-ENTITY path as entmake,
;;; so entlast / entnext / reactors see them. Unknown commands and
;;; malformed input degrade to record-only — never a signal.

(defun %split-string-on (character string)
  (loop with start = 0
        for pos = (position character string :start start)
        collect (subseq string start (or pos (length string)))
        while pos
        do (setf start (1+ pos))))

(defun %numeric-token-p (token)
  (and (stringp token)
       (plusp (length token))
       (every (lambda (c) (find c "0123456789.+-eE")) token)
       (some #'digit-char-p token)))

(defun %command-token-number (token)
  "The double-float value of a numeric command TOKEN, or NIL."
  (when (%numeric-token-p token)
    (let ((value (ignore-errors
                   (let ((*read-default-float-format* 'double-float))
                     (with-input-from-string (stream token)
                       (read stream))))))
      (and (realp value) (coerce value 'double-float)))))

(defun %command-token-point (token)
  "The 3D doubles list of an \"x,y[,z]\" command TOKEN, or NIL."
  (when (and (stringp token) (find #\, token))
    (let ((numbers (mapcar #'%command-token-number
                           (%split-string-on #\, token))))
      (when (and (<= 2 (length numbers) 3)
                 (every #'identity numbers))
        (list (first numbers) (second numbers)
              (or (third numbers) 0.0d0))))))

(defun %command-name (token)
  "The upcased command name of TOKEN with the \".\" (English) and \"_\"
\(non-localized) prefix modifiers stripped; NIL for tokens that read as
data (numbers, points, RETURN, PAUSE). A leading \"-\" is NOT a
modifier — it marks a command whose user interface is projected on the
command prompt (the BricsCAD/AutoCAD \"-COMMAND\" convention) — so it
stays part of the name. A dash form may be registered explicitly (a
distinct \"-FOO\" command), and when it is, it wins; otherwise the shell
dispatch (cadgui-translate-input-line) strips the \"-\" and runs the base
command FOO in projected mode."
  (and (stringp token)
       (plusp (length token))
       (not (string= token "\\"))
       (not (%command-token-point token))
       (not (%command-token-number token))
       (let ((name (string-left-trim "._" token)))
         (and (plusp (length name)) (string-upcase name)))))

(defun %command-option-p (token &rest spellings)
  "True when TOKEN spells one of the command-option SPELLINGS,
tolerating the \"_\" non-localized prefix."
  (and (stringp token)
       (member (string-left-trim "_" token) spellings
               :test #'string-equal)
       t))

(defun %current-layer-name (host)
  (let ((cell (ignore-errors (cador-sysvar host "CLAYER"))))
    (or (and cell (stringp (sysvar-cell-value cell))
             (sysvar-cell-value cell))
        "0")))

(defun %current-text-style-name (host)
  (let ((cell (ignore-errors (cador-sysvar host "TEXTSTYLE"))))
    (or (and cell (stringp (sysvar-cell-value cell))
             (sysvar-cell-value cell))
        "Standard")))

(defun %cecolor-aci (host)
  "The current CECOLOR as an explicit AutoCAD Color Index 1..255, or NIL when it
is BYLAYER (256), BYBLOCK (0), unset, or a surface this ACI storage cannot hold
(a colour name / true colour). New command-created entities take this value as
their group 62 so they draw in the current colour, as in AutoCAD / BricsCAD."
  (let* ((raw (%sysvar-value host "CECOLOR" nil))
         (aci (and raw (ignore-errors (%coerce-colour-sysvar-value raw "CECOLOR")))))
    (and (integerp aci) (<= 1 aci 255) aci)))

(defun %command-entity (host data)
  ;; cecolor-not-applied-to-new-entities: give a new entity the current CECOLOR
  ;; (group 62) when CECOLOR is an explicit ACI and the entity has no colour yet.
  ;; BYLAYER / BYBLOCK add no 62 (the entity is BYLAYER / BYBLOCK by absence).
  (let ((aci (%cecolor-aci host)))
    (%host-add-entity host
                      (if (and aci (not (assoc 62 data :test #'eql)))
                          (append data (list (cons 62 aci)))
                          data)
                      'command)))

(defun %cmd-line (host tokens)
  "LINE: a connected run of segments. Each point drawn so far anchors the
next segment, which is committed as soon as its endpoint arrives (so the
chain grows on the canvas as it is entered, like AutoCAD/BricsCAD LINE).
The run ends on RETURN (an empty \"\" token, or a nil argument which
command-token-from-value has already turned into \"\"), on Close, or at
end of input.

PARITY (cadgui-3 deliverable 1): when the argument TOKENS run out WITHOUT
a terminator, LINE stays active and keeps reading points from the prompt
stream -- so (command \"_LINE\" p1 p2) leaves it asking for the next
point, while (command \"_LINE\" p1 p2 nil) / (... \"\") draw exactly that
one segment and stop. The continuation read goes through READ-PROMPT-LINE,
the park seam: an interactive host (the cadgui canvas) parks for the next
click; a scripted/batch stream reads its next line; no stream, or end of
stream, returns :eof and ends the run -- so a non-interactive caller that
passes no terminator still just draws the points it gave."
  (let ((layer (%current-layer-name host))
        (first-point nil)
        (prev nil)
        (count 0)
        (closed nil)
        (terminated nil))
    (labels ((emit (a b)
               (%command-entity host
                                (list (cons 0 "LINE") (cons 8 layer)
                                      (cons 10 (copy-list a))
                                      (cons 11 (copy-list b)))))
             (add-point (point)
               (when prev (emit prev point))
               (unless first-point (setf first-point point))
               (setf prev point)
               (incf count)))
      ;; Phase 1 -- the argument tokens.
      (loop
        (let ((token (first tokens)))
          (cond
            ((null tokens) (return))
            ((equal token "") (pop tokens) (setf terminated t) (return))
            ((%command-token-point token)
             (add-point (%command-token-point token))
             (pop tokens))
            ((%command-option-p token "c" "close")
             (setf closed t terminated t) (pop tokens) (return))
            (t (return)))))
      ;; Phase 2 -- stay active and read more points through the park seam,
      ;; but only when the argument list neither terminated the run nor left
      ;; an unconsumed token for the caller to interpret.
      (when (and (not terminated) (null tokens))
        (loop
          (let ((line (read-prompt-line host)))
            (if (eq line :eof)
                (return)
                (let ((trimmed (string-trim '(#\Space #\Tab #\Return) line)))
                  (cond
                    ((string= trimmed "") (return))              ; RETURN ends
                    ((%command-option-p trimmed "c" "close")
                     (setf closed t) (return))
                    (t (let ((point (parse-coordinate-list trimmed)))
                         (if point
                             (add-point point)
                             (return)))))))))) ; non-point ends the run
      (when (and closed (<= 3 count) first-point prev)
        (emit prev first-point)))
    tokens))

;;; cadgui-3 slice 3b -- engine command-loop parity for the draw commands
;;; beyond LINE. The same park seam %cmd-line uses: when a draw command's
;;; argument tokens do not supply all its input, it stays active and prompts
;;; for the rest through READ-PROMPT-LINE -- the cadgui canvas parks for a
;;; click, a script reads its next line, and end of input ends the command
;;; (so a non-interactive caller that gives exactly the tokens it means still
;;; works). LINE is variable-arity (read until RETURN); CIRCLE and ARC are
;;; fixed-arity (read exactly their points), so they prompt a fixed count.

(defun %cmd-prompt-point (host)
  "Read one point from HOST's prompt stream through the park seam. NIL on
RETURN, a non-point, or end of input -- the signal that point input stops."
  (let ((line (read-prompt-line host)))
    (unless (eq line :eof)
      (let ((trimmed (string-trim '(#\Space #\Tab #\Return) line)))
        (unless (string= trimmed "")
          (parse-coordinate-list trimmed))))))

(defun %cmd-prompt-radius (host center)
  "Read a circle/arc radius from the park seam: a number is the radius, a
point is a point on the circle (radius = its distance from CENTER). NIL on
RETURN, no input, or end of input."
  (let ((line (read-prompt-line host)))
    (unless (eq line :eof)
      (let ((trimmed (string-trim '(#\Space #\Tab #\Return) line)))
        (unless (string= trimmed "")
          (or (%command-token-number trimmed)
              (let ((p (parse-coordinate-list trimmed)))
                (and p (%vlen (list (- (first p) (first center))
                                    (- (second p) (second center))))))))))))

(defun %cmd-collect-points-upto (host tokens n)
  "Collect up to N points: first the leading point TOKENS, then -- if fewer
than N and HOST has input -- prompt for the rest through the park seam.
Returns (values POINTS REMAINING-TOKENS)."
  (let ((points '()))
    (loop while (and (< (length points) n) (%command-token-point (first tokens)))
          do (push (%command-token-point (first tokens)) points) (pop tokens))
    (when host
      (loop while (< (length points) n)
            for p = (%cmd-prompt-point host)
            while p do (push p points)))
    (values (nreverse points) tokens)))

(defun %cmd-circle (host tokens)
  "CIRCLE: centre point, then radius. Missing input is prompted for through
the park seam, so (command \"_CIRCLE\") and (command \"_CIRCLE\" c) stay
active and ask for the rest like AutoCAD/BricsCAD; end of input ends the
command. The radius may be a number or a point on the circle (its distance
from the centre)."
  (let ((center (%command-token-point (first tokens))))
    (if center
        (pop tokens)
        (setf center (%cmd-prompt-point host)))
    (when center
      (let* ((rtok (first tokens))
             (radius (cond ((%command-token-number rtok) (pop tokens)
                            (%command-token-number rtok))
                           ((%command-token-point rtok)
                            (let ((p (%command-token-point rtok)))
                              (pop tokens)
                              (%vlen (list (- (first p) (first center))
                                           (- (second p) (second center))))))
                           (t (%cmd-prompt-radius host center)))))
        (when (and radius (plusp radius))
          (%command-entity host
                           (list (cons 0 "CIRCLE")
                                 (cons 8 (%current-layer-name host))
                                 (cons 10 center) (cons 40 radius)))))))
  tokens)

(defparameter *text-justifications*
  ;; option -> (72-horizontal . 73-vertical)
  '(("L" . (0 . 0)) ("C" . (1 . 0)) ("R" . (2 . 0))
    ("A" . (3 . 0)) ("M" . (4 . 0)) ("F" . (5 . 0))
    ("TL" . (0 . 3)) ("TC" . (1 . 3)) ("TR" . (2 . 3))
    ("ML" . (0 . 2)) ("MC" . (1 . 2)) ("MR" . (2 . 2))
    ("BL" . (0 . 1)) ("BC" . (1 . 1)) ("BR" . (2 . 1)))
  "The TEXT command's justification options mapped onto the DXF
72 (horizontal) and 73 (vertical) group values.")

(defun %cmd-text (host tokens)
  "TEXT [_Justify OPT | _Style NAME]… POINT HEIGHT ROTATION STRING.
ROTATION is command input, read in decimal degrees (AUNITS 0, the
factory default) and stored in radians per the entget convention.
SPEC-UNCERTAIN: AUNITS/ANGDIR-sensitive angular input is not modelled
\(deferred-spec-research.issue)."
  (let ((justification '(0 . 0)) (style nil) (point nil))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return-from %cmd-text tokens))
          ((%command-option-p token "j" "justify")
           (pop tokens)
           (let ((option (and (stringp (first tokens))
                              (string-upcase
                               (string-left-trim "_" (pop tokens))))))
             (setf justification
                   (or (cdr (assoc option *text-justifications*
                                   :test #'string-equal))
                       '(0 . 0)))))
          ((%command-option-p token "s" "style")
           (pop tokens)
           (when (stringp (first tokens))
             (setf style (pop tokens))))
          ((%command-token-point token)
           (setf point (%command-token-point token))
           (pop tokens)
           (return))
          (t (return-from %cmd-text tokens)))))
    (let ((height (%command-token-number (first tokens))))
      (unless height (return-from %cmd-text tokens))
      (pop tokens)
      (let ((rotation (%command-token-number (first tokens))))
        (unless rotation (return-from %cmd-text tokens))
        (pop tokens)
        (let ((text (first tokens)))
          (unless (stringp text) (return-from %cmd-text tokens))
          (pop tokens)
          (let ((h (car justification))
                (v (cdr justification)))
            (%command-entity
             host
             (append (list (cons 0 "TEXT")
                           (cons 8 (%current-layer-name host))
                           (cons 10 (copy-list point))
                           (cons 40 height)
                           (cons 50 (* rotation (/ pi 180.0d0)))
                           (cons 1 text)
                           (cons 7 (or style (%current-text-style-name host)))
                           (cons 72 h) (cons 73 v))
                     ;; A non-default justification aligns on group 11.
                     (unless (and (zerop h) (zerop v))
                       (list (cons 11 (copy-list point)))))))))))
  tokens)

(defun %cmd-attdef (host tokens)
  "ATTDEF TAG PROMPT DEFAULT POINT HEIGHT ROTATION: define one attribute
as an ATTDEF entity. TAG is the attribute's name (upcased, as the
vendors store it); PROMPT is the string shown when a block carrying the
attribute is inserted; DEFAULT is its default value (\"\" for none).
POINT HEIGHT ROTATION place the label exactly as TEXT does -- ROTATION
is command input in decimal degrees (AUNITS 0) and stored in radians.
The attribute flags (group 70) default to 0 (a visible, variable
attribute). The vendors' -ATTDEF opens with a Mode toggle loop
\(Invisible / Constant / Verify / Preset / ...); that is deferred, so the
bounded positional form here defines a plain visible attribute."
  (let ((tag (first tokens)))
    (unless (and (stringp tag) (plusp (length tag)) (not (%command-name-p tag)))
      (return-from %cmd-attdef tokens))
    (pop tokens)
    (let ((prompt (and (stringp (first tokens)) (pop tokens))))
      (unless prompt (return-from %cmd-attdef tokens))
      (let ((default (and (stringp (first tokens)) (pop tokens))))
        (unless default (return-from %cmd-attdef tokens))
        (let ((point (%command-token-point (first tokens))))
          (unless point (return-from %cmd-attdef tokens))
          (pop tokens)
          (let ((height (%command-token-number (first tokens))))
            (unless height (return-from %cmd-attdef tokens))
            (pop tokens)
            (let ((rotation (%command-token-number (first tokens))))
              (unless rotation (return-from %cmd-attdef tokens))
              (pop tokens)
              (%command-entity
               host
               (list (cons 0 "ATTDEF")
                     (cons 8 (%current-layer-name host))
                     (cons 10 (copy-list point))
                     (cons 40 height)
                     (cons 1 default)
                     (cons 2 (string-upcase tag))
                     (cons 3 prompt)
                     (cons 70 0)
                     (cons 50 (* rotation (/ pi 180.0d0)))
                     (cons 7 (%current-text-style-name host))))))))))
  tokens)

(defparameter *rename-kinds*
  ;; RENAME / PURGE keyword -> (TABLE-KIND ENTITY-REF-GROUP CURRENT-SYSVAR).
  ;; Block and the rarer tables (UCS, View, Viewport) are deferred -- they need
  ;; block-record / ownership handling, not a single naming group.
  '(("LAYER"     :layer    8 "CLAYER")
    ("LTYPE"     :ltype    6 "CELTYPE")
    ("LINETYPE"  :ltype    6 "CELTYPE")
    ("STYLE"     :style    7 "TEXTSTYLE")
    ("TEXTSTYLE" :style    7 "TEXTSTYLE")
    ("DIMSTYLE"  :dimstyle 3 "DIMSTYLE"))
  "Symbol-table kinds RENAME and PURGE handle, each with the entity group that
names such a record and the sysvar holding the current one of that kind.")

(defun %rename-update-references (host group sysvar old new)
  "Rewrite every reference to a renamed record from OLD to NEW: GROUP on every
entity; for a linetype (group 6) a layer record's own group-6 linetype; and the
current-record SYSVAR when it named OLD. Names compare case-insensitively."
  (maphash (lambda (handle entity)
             (declare (ignore handle))
             (let ((v (%entity-group-value entity group)))
               (when (and (stringp v) (string-equal v old))
                 (%entity-set-group entity group new))))
           (cador-entities host))
  (when (= group 6)
    (maphash (lambda (name record)
               (declare (ignore name))
               (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) 6)))
                                    (symbol-table-record-data record))))
                 (when (and pair (stringp (cdr pair)) (string-equal (cdr pair) old))
                   (setf (cdr pair) new))))
             (cador-table host :layer)))
  (when sysvar
    (let ((cur (%sysvar-value host sysvar nil)))
      (when (and (stringp cur) (string-equal cur old))
        (cador-set-sysvar host sysvar new)))))

;;; --- Block and table-only (UCS / View) RENAME / PURGE ----------------------
;;;
;;; deferred-rename-purge-block-and-rare-tables. A block is not a single naming
;;; group on flat entities: its definition is a :block-record table record AND a
;;; drawing-block registry entry AND a run of owned entities, and INSERTs name it
;;; on group 2. UCS / View records have no entity reference at all -- they are
;;; named from header / viewport state -- so they rename and purge by a
;;; table-only pass.

(defun %block-space-protected-p (name)
  "True iff block NAME is a layout (model / paper) space block, which RENAME and
PURGE must never touch."
  (and (stringp name)
       (or (and (>= (length name) 12) (string-equal (subseq name 0 12) "*Model_Space"))
           (and (>= (length name) 12) (string-equal (subseq name 0 12) "*Paper_Space")))))

(defun %block-user-renameable-p (name)
  "True iff block NAME may be renamed: a plain user block, not a layout space
block nor an anonymous / system block (whose name starts with '*')."
  (and (stringp name) (plusp (length name)) (char/= (char name 0) #\*)))

(defun %rename-block (host old new)
  "Rename block OLD to NEW: re-key the :block-record table and the drawing block
registry (header group 2), rewrite every owned entity's block field, rewrite the
group-2 reference on every INSERT of OLD, follow a dynamic-block descriptor, and
retarget an open block-edit session. Refuses a layout / anonymous block, a
missing OLD, or a NEW already in use. Returns T on success."
  (let ((drawing (cador-active-drawing host)))
    (when (and (%block-user-renameable-p old)
               (%block-user-renameable-p new)
               (or (cador-find-table-record host :block-record old)
                   (clautolisp.drawing:find-block drawing old))
               (not (cador-find-table-record host :block-record new))
               (not (clautolisp.drawing:find-block drawing new)))
      (let ((members (clautolisp.drawing:block-entities drawing old)))
        (cador-rename-table-record host :block-record old new)
        (let ((header (clautolisp.drawing:find-block drawing old)))
          (when header
            (remhash old (clautolisp.drawing:drawing-blocks drawing))
            (let ((pair (assoc 2 header)))
              (when pair (setf (cdr pair) new)))
            (setf (gethash new (clautolisp.drawing:drawing-blocks drawing)) header)))
        (dolist (e members) (setf (entity-handle-block e) new))
        (maphash (lambda (h e)
                   (declare (ignore h))
                   (when (and (eq (entity-handle-kind e) :insert)
                              (let ((n (%entity-group-value e 2)))
                                (and (stringp n) (string-equal n old))))
                     (%entity-set-group e 2 new)))
                 (cador-entities host))
        (let ((d (gethash old (cador-dynamic-blocks host))))
          (when d
            (remhash old (cador-dynamic-blocks host))
            (setf (gethash new (cador-dynamic-blocks host)) d)))
        (let ((s (cador-block-edit-session host)))
          (when (and s (stringp (first s)) (string-equal (first s) old))
            (setf (first s) new)))
        t))))

(defun %purge-blocks (host)
  "Remove every :block-record whose block no INSERT (or dimension group-2) names,
except a layout space block and the block being edited; drops the removed block's
owned geometry, its registry entry and any dynamic-block descriptor. Returns the
removed names."
  (let* ((drawing (cador-active-drawing host))
         (referenced (%purge-referenced-names host 2))
         (edit (car (cador-block-edit-session host)))
         (victims '()))
    (maphash (lambda (name record)
               (declare (ignore record))
               (unless (or (%block-space-protected-p name)
                           (gethash name referenced)
                           (and (stringp edit) (string-equal name edit)))
                 (push name victims)))
             (cador-table host :block-record))
    (dolist (name victims)
      (dolist (e (clautolisp.drawing:block-entities drawing name))
        (%erase-entity-and-run host e))
      (cador-remove-table-record host :block-record name)
      (remhash name (clautolisp.drawing:drawing-blocks drawing))
      (remhash name (cador-dynamic-blocks host)))
    victims))

(defun %rename-table-only (host kind old new current-sysvar)
  "Rename a table-only record (UCS / View): re-key the KIND table and, when
CURRENT-SYSVAR named OLD, point it at NEW. Returns T on success."
  (when (cador-rename-table-record host kind old new)
    (when (and current-sysvar
               (let ((v (%sysvar-value host current-sysvar nil)))
                 (and (stringp v) (string-equal v old))))
      (ignore-errors (cador-set-sysvar host current-sysvar new)))
    t))

(defun %purge-table-only (host kind current-sysvar)
  "Purge a table-only kind (UCS / View): drop every record except the current one
named by CURRENT-SYSVAR. Returns the removed names."
  (let ((current (and current-sysvar (%sysvar-value host current-sysvar nil)))
        (victims '()))
    (maphash (lambda (name record)
               (declare (ignore record))
               (unless (and (stringp current) (string-equal name current))
                 (push name victims)))
             (cador-table host kind))
    (dolist (name victims) (cador-remove-table-record host kind name))
    victims))

(defun %rename-vport (host old new)
  "Rename a saved viewport configuration OLD to NEW. The live =*Active= record is
the current unsaved configuration, not a saved one: it is never renamed, and is
not a valid target. Re-keys both the :vport table and the saved-configuration
store (%cador-viewport-configurations) so they stay in step. Returns T on
success, NIL when OLD is =*Active= or absent, or NEW is =*Active= or already a
configuration name."
  (when (or (string-equal old "*Active") (string-equal new "*Active"))
    (return-from %rename-vport nil))
  (when (cador-rename-table-record host :vport old new)
    (let* ((configs (%cador-viewport-configurations host))
           (saved (gethash old configs)))
      (when saved
        (remhash old configs)
        (setf (gethash new configs) saved)))
    t))

(defun %purge-vports (host)
  "Purge saved viewport configurations: drop every :vport record except the live
=*Active= one, from both the table and the saved-configuration store (via
%vports-delete). Returns the removed names."
  (let ((victims '()))
    (maphash (lambda (name record)
               (declare (ignore record))
               (unless (string-equal name "*Active")
                 (push name victims)))
             (cador-table host :vport))
    (dolist (name victims) (%vports-delete host name))
    victims))

(defun %cmd-rename (host tokens)
  "RENAME TYPE OLD NEW: rename a symbol-table record and update every reference
to it. TYPE is Layer / LType (Linetype) / Style (Textstyle) / Dimstyle / Block /
UCS / View / Viewport. OLD must exist and NEW must be free (names compare
case-insensitively). For the entity-group kinds the per-kind table is re-keyed,
the record's own name rewritten, and the naming group rewritten on every entity
that referenced OLD (8 layer, 6 linetype, 7 text style, 3 dimstyle), plus a
layer's linetype reference and the current-record sysvar. Block also rewrites the
drawing block registry, the owned run and every INSERT (group 2); UCS / View are
a table-only re-key (UCS follows UCSNAME); Viewport re-keys a saved viewport
configuration in both the :vport table and the configuration store (the live
*Active configuration is not renamed)."
  (let* ((type (and (stringp (first tokens))
                    (string-upcase (string-left-trim "_" (first tokens)))))
         (spec (and type (assoc type *rename-kinds* :test #'string=))))
    (unless (or spec (member type '("BLOCK" "UCS" "VIEW" "VIEWPORT" "VPORT")
                             :test #'string=))
      (return-from %cmd-rename tokens))
    (pop tokens)
    (let ((old (and (stringp (first tokens)) (pop tokens))))
      (unless old (return-from %cmd-rename tokens))
      (let ((new (and (stringp (first tokens)) (pop tokens))))
        (unless new (return-from %cmd-rename tokens))
        (cond
          (spec (when (cador-rename-table-record host (second spec) old new)
                  (%rename-update-references host (third spec) (fourth spec) old new)))
          ((string= type "BLOCK") (%rename-block host old new))
          ((string= type "UCS") (%rename-table-only host :ucs old new "UCSNAME"))
          ((string= type "VIEW") (%rename-table-only host :view old new nil))
          ((member type '("VIEWPORT" "VPORT") :test #'string=)
           (%rename-vport host old new))))))
  tokens)

(defparameter *purge-protected*
  '((:layer    "0")
    (:ltype    "Continuous" "ByLayer" "ByBlock")
    (:style    "Standard")
    (:dimstyle "Standard"))
  "Per-kind symbol-table records PURGE must never remove, even when
unreferenced -- the undeletable defaults the vendors keep.")

(defun %purge-referenced-names (host group)
  "An EQUALP hash set of the record names referenced by GROUP across every
entity; for a linetype (group 6) a layer record's own default linetype counts
as a reference too."
  (let ((seen (make-hash-table :test #'equalp)))
    (maphash (lambda (handle entity)
               (declare (ignore handle))
               (let ((v (%entity-group-value entity group)))
                 (when (stringp v) (setf (gethash v seen) t))))
             (cador-entities host))
    (when (= group 6)
      (maphash (lambda (name record)
                 (declare (ignore name))
                 (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) 6)))
                                      (symbol-table-record-data record))))
                   (when (and pair (stringp (cdr pair)))
                     (setf (gethash (cdr pair) seen) t))))
               (cador-table host :layer)))
    seen))

(defun %cmd-purge (host tokens)
  "PURGE TYPE: remove every KIND symbol-table record that no entity references,
except the undeletable defaults (layer \"0\"; linetype \"Continuous\" /
\"ByLayer\" / \"ByBlock\"; style / dimstyle \"Standard\") and the current record
of that kind (the CLAYER / CELTYPE / TEXTSTYLE / DIMSTYLE sysvar). TYPE is Layer
/ LType (Linetype) / Style (Textstyle) / Dimstyle / Block / UCS / View /
Viewport. Block removes a block no INSERT names (dropping its owned geometry),
keeping the layout space blocks and the block being edited; UCS / View drop every
record except the current (UCSNAME); Viewport drops every saved viewport
configuration except the live *Active one. The entity-group reference pass is
the inverse of RENAME's and shares its kind map."
  (let* ((type (and (stringp (first tokens))
                    (string-upcase (string-left-trim "_" (first tokens)))))
         (spec (and type (assoc type *rename-kinds* :test #'string=))))
    (unless (or spec (member type '("BLOCK" "UCS" "VIEW" "VIEWPORT" "VPORT")
                             :test #'string=))
      (return-from %cmd-purge tokens))
    (when (member type '("BLOCK" "UCS" "VIEW" "VIEWPORT" "VPORT") :test #'string=)
      (pop tokens)
      (cond ((string= type "BLOCK") (%purge-blocks host))
            ((string= type "UCS") (%purge-table-only host :ucs "UCSNAME"))
            ((string= type "VIEW") (%purge-table-only host :view nil))
            ((member type '("VIEWPORT" "VPORT") :test #'string=)
             (%purge-vports host)))
      (return-from %cmd-purge tokens))
    (pop tokens)
    (let* ((kind (second spec))
           (group (third spec))
           (sysvar (fourth spec))
           (referenced (%purge-referenced-names host group))
           (protected (rest (assoc kind *purge-protected*)))
           (current (and sysvar (%sysvar-value host sysvar nil)))
           (table (cador-table host kind))
           (victims '()))
      (maphash (lambda (name record)
                 (declare (ignore record))
                 (unless (or (gethash name referenced)
                             (member name protected :test #'string-equal)
                             (and (stringp current) (string-equal name current)))
                   (push name victims)))
               table)
      (dolist (name victims) (cador-remove-table-record host kind name))))
  tokens)

(defun %cmd-donut (host tokens)
  "DONUT: inside diameter, outside diameter, then center points until
RETURN. Each donut is the vendors' closed two-arc LWPOLYLINE with
constant width."
  (let ((inside (%command-token-number (first tokens))))
    (unless inside (return-from %cmd-donut tokens))
    (pop tokens)
    (let ((outside (%command-token-number (first tokens))))
      (unless outside (return-from %cmd-donut tokens))
      (pop tokens)
      (let ((radius (/ (+ inside outside) 4.0d0))
            (width (/ (- outside inside) 2.0d0))
            (layer (%current-layer-name host)))
        (loop
          (let ((token (first tokens)))
            (cond
              ((null tokens) (return))
              ((equal token "") (pop tokens) (return))
              ((%command-token-point token)
               (let ((center (%command-token-point token)))
                 (pop tokens)
                 (%command-entity
                  host
                  (list (cons 0 "LWPOLYLINE")
                        (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                        (cons 8 layer)
                        (cons 90 2) (cons 70 1) (cons 43 width)
                        (cons 10 (list (- (first center) radius)
                                       (second center)))
                        (cons 42 1.0d0)
                        (cons 10 (list (+ (first center) radius)
                                       (second center)))
                        (cons 42 1.0d0)))))
              (t (return))))))))
  tokens)

(defun %cmd-solid (host tokens)
  "SOLID: three or four corner points, then RETURN. A three-point
solid repeats the third corner, as the vendors do."
  (let ((points '()))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-token-point token)
           (push (%command-token-point token) points)
           (pop tokens))
          (t (return)))))
    (let ((points (nreverse points)))
      (when (<= 3 (length points))
        (let ((p1 (first points)) (p2 (second points))
              (p3 (third points)) (p4 (or (fourth points) (third points))))
          (%command-entity host
                           (list (cons 0 "SOLID")
                                 (cons 8 (%current-layer-name host))
                                 (cons 10 p1) (cons 11 p2)
                                 (cons 12 p3) (cons 13 p4)))))))
  tokens)

(defun %entsel-token-p (token)
  "Whether TOKEN is the ENTSEL form (ename point) COMMAND passes live."
  (and (consp token)
       (typep (first token) 'clautolisp.autolisp-runtime:autolisp-ename)))

(defun %entsel-entity (host token)
  "The entity of an ENTSEL-form TOKEN (and, second value, its pick point)."
  (values (cador-find-entity-by-handle
           host (clautolisp.autolisp-runtime:autolisp-ename-value (first token)))
          (second token)))

(defun %command-selection (host tokens)
  "Consume object-selection input: live selection sets, entity-handle
tokens and the _Last option, up to the closing RETURN. Returns
\(values ENTITY-HANDLES REMAINING-TOKENS)."
  (let ((entities '()))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((%entsel-token-p token)
           (let ((entity (%entsel-entity host token)))
             (when entity (pushnew entity entities)))
           (pop tokens))
          ;; A raw ename (a host caller handing one straight in; COMMAND
          ;; itself spells an ename as its handle string).
          ((typep token 'clautolisp.autolisp-runtime:autolisp-ename)
           (let ((entity (cador-find-entity-by-handle
                          host (clautolisp.autolisp-runtime:autolisp-ename-value token))))
             (when entity (pushnew entity entities)))
           (pop tokens))
          ((typep token 'clautolisp.autolisp-runtime:autolisp-pickset)
           (let ((set (ignore-errors (ap->pickset host token 'command))))
             (when set
               (dolist (entity (pickset-members set))
                 (when (and entity (not (entity-handle-deleted-p entity)))
                   (push entity entities)))))
           (pop tokens))
          ((not (stringp token)) (return))
          ((equal token "") (pop tokens) (return))
          ;; Window / Crossing + two corners (alref Phase 4 S2): entities
          ;; wholly inside, or inside-or-crossing, the rectangle.
          ((and (%command-option-p token "w" "window" "c" "crossing")
                (%command-token-point (second tokens))
                (%command-token-point (third tokens)))
           (let ((crossing (%command-option-p token "c" "crossing")))
             (dolist (entity (%window-selection host
                                                (%command-token-point (second tokens))
                                                (%command-token-point (third tokens))
                                                crossing))
               (pushnew entity entities))
             (setf tokens (cdddr tokens))))
          ;; A point picks the object under it (the newest, as the vendors
          ;; pick the topmost); a point on nothing ends the selection.
          ((%command-token-point token)
           (let ((entity (%pick-entity host (%command-token-point token))))
             (unless entity (return))
             (pushnew entity entities)
             (pop tokens)))
          ((%command-option-p token "l" "last")
           (let* ((ename (host-entlast host))
                  (entity
                    (and ename
                         (cador-find-entity-by-handle
                          host
                          (clautolisp.autolisp-runtime:autolisp-ename-value
                           ename)))))
             (when entity (push entity entities)))
           (pop tokens))
          ((let ((entity (safe-find-entity (cador-active-drawing host)
                                           token)))
             (when entity (push entity entities) t))
           (pop tokens))
          (t (return)))))
    (values (nreverse entities) tokens)))

(defun %erase-entity-and-run (host entity)
  "Mark ENTITY and its subentity run (330-owned ATTRIBs / VERTEXes /
SEQEND) deleted."
  (dolist (handle (%entity-subentity-handles host entity))
    (let ((sub (cador-find-entity-by-handle host handle)))
      (when sub (setf (entity-handle-deleted-p sub) t))))
  (setf (entity-handle-deleted-p entity) t))

(defun %cmd-erase (host tokens)
  "ERASE: object selection, then RETURN."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (dolist (entity entities)
      (%erase-entity-and-run host entity))
    tokens))

(defun %cmd-move (host tokens)
  "MOVE: object selection, RETURN, base point, second point."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((from (%command-token-point (first tokens))))
      (when from
        (pop tokens)
        (let ((to (%command-token-point (first tokens))))
          (when to
            (pop tokens)
            (let ((dx (- (first to) (first from)))
                  (dy (- (second to) (second from)))
                  (dz (- (third to) (third from))))
              (dolist (entity entities)
                (%entity-translate entity dx dy dz)
                (dolist (handle (%entity-subentity-handles host entity))
                  (let ((sub (cador-find-entity-by-handle host handle)))
                    (when sub (%entity-translate sub dx dy dz)))))
              (cador-notify-entities-modified host entities))))))
    tokens))

(defun %cmd-copy (host tokens)
  "COPY: object selection, RETURN, base point, second point — clones
the selection (subentity runs included) displaced by the two points."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((from (%command-token-point (first tokens))))
      (when from
        (pop tokens)
        (let ((to (%command-token-point (first tokens))))
          (when to
            (pop tokens)
            (let ((dx (- (first to) (first from)))
                  (dy (- (second to) (second from)))
                  (dz (- (third to) (third from))))
              (dolist (entity entities)
                (let ((clone (%clone-entity-with-run host entity)))
                  (%entity-translate clone dx dy dz)
                  (dolist (handle (%entity-subentity-handles host clone))
                    (let ((sub (cador-find-entity-by-handle host handle)))
                      (when sub (%entity-translate sub dx dy dz)))))))))))
    tokens))

(defun %cmd-rotate (host tokens)
  "ROTATE: object selection, RETURN, base point, rotation angle —
command angular input, read in decimal degrees (the TEXT note on
AUNITS applies) and applied in radians."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((base (%command-token-point (first tokens))))
      (when base
        (pop tokens)
        (let ((angle (%command-token-number (first tokens))))
          (when angle
            (pop tokens)
            (let ((radians (* angle (/ pi 180.0d0)))
                  (bx (first base))
                  (by (second base)))
              (dolist (entity entities)
                (%entity-rotate-one entity bx by radians)
                (dolist (handle (%entity-subentity-handles host entity))
                  (let ((sub (cador-find-entity-by-handle host handle)))
                    (when sub
                      (%entity-rotate-one sub bx by radians)))))
              (cador-notify-entities-modified host entities))))))
    tokens))

(defun %cmd-block (host tokens)
  "-BLOCK: block name, base point, object selection, RETURN. Registers
the definition and ABSORBS the selected entities into it — translated
so the base point becomes the definition origin, leaving model space —
the vendor command contract. A same-name definition is redefined (its
previous contents erased), which the SCHMS factory guarantees never
happens (it purges beforehand)."
  (let ((name (first tokens)))
    (unless (and (stringp name)
                 (plusp (length name))
                 (not (%command-token-point name))
                 (not (%command-token-number name))
                 (not (equal name "?")))
      (return-from %cmd-block tokens))
    (pop tokens)
    (let ((base (%command-token-point (first tokens))))
      (unless base (return-from %cmd-block tokens))
      (pop tokens)
      (multiple-value-bind (entities tokens) (%command-selection host tokens)
        ;; Redefinition: the previous contents are erased.
        (when (cador-find-table-record host :block-record name)
          (loop for handle in (cador-creation-order host)
                for entity = (gethash handle (cador-entities host))
                when (and entity
                          (entity-handle-block entity)
                          (string-equal (entity-handle-block entity) name))
                  do (setf (entity-handle-deleted-p entity) t)))
        (let ((header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 0)
                            (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
          (cador-add-table-record
           host (make-symbol-table-record :kind :block-record
                                          :name name :data header))
          (clautolisp.drawing:add-block (cador-active-drawing host)
                                        name header))
        (let ((dx (- (first base)))
              (dy (- (second base)))
              (dz (- (third base))))
          (dolist (entity entities)
            (setf (entity-handle-block entity) name)
            (%entity-translate entity dx dy dz)
            (dolist (handle (%entity-subentity-handles host entity))
              (let ((sub (cador-find-entity-by-handle host handle)))
                (when sub
                  (setf (entity-handle-block sub) name)
                  (%entity-translate sub dx dy dz))))))
        tokens))))

;;; --- The 14 SCHMS-driven commands (schms-call-inventory §7/§9) ----
;;;
;;; The SCHMS+ corpus drives 21 vendor commands through (command ...); the 10
;;; above cover LINE/CIRCLE/TEXT/DONUT/SOLID/ERASE/MOVE/COPY/ROTATE/BLOCK. The
;;; handlers below add the remaining ones so a driven sequence keeps flowing
;;; (%EXECUTE-COMMAND-TOKENS stops at the first UNKNOWN name — a recognised
;;; no-op still consumes its tokens and lets the next command run). Geometry and
;;; table commands mutate the model; ZOOM/UCS/BROWSER/SHELL and the deferred
;;; edit paths (BREAK/PEDIT) are recognised token-consumers with no model effect
;;; (correct for the viewport/OS commands; a documented approximation for the
;;; edit ones). Malformed input still degrades to record-only — never a signal.

(defun %plain-string-token (token)
  "TOKEN as a name/value string: a non-empty string that is not the PAUSE
token and does not read as a coordinate point. Numbers pass (they are strings
here); callers that need a number use %COMMAND-TOKEN-NUMBER."
  (and (stringp token)
       (plusp (length token))
       (not (string= token "\\"))
       (not (%command-token-point token))
       token))

(defun %explicit-command-token-p (token)
  "True when TOKEN is an explicit command invocation — the SCHMS idiom drives
commands DOT-prefixed (`._LINE', `.LINE'), and the console dash forms
(`-INSERT', `-LAYER') are dash+letter. An option like `_e' (underscore only)
is NOT one. Used to find where a following command begins amid free-text input
(a no-op's tail, INSERT attribute values), which a bare word cannot be told
apart from otherwise."
  (and (stringp token)
       (>= (length token) 2)
       (or (char= (char token 0) #\.)                     ; ._CMD / .CMD
           (and (char= (char token 0) #\-)                ; -CMD dash form
                (alpha-char-p (char token 1))))))

(defun %consume-through-return (tokens)
  "Drop a no-op command's remaining input: tokens up to and including the first
RETURN (\"\"), stopping early at the next EXPLICIT (dot/dash-prefixed) command
so a following `._LINE'/`-INSERT' still runs. Options like `_e' are consumed."
  (loop
    (cond ((null tokens) (return tokens))
          ((equal (first tokens) "") (return (rest tokens)))
          ((%explicit-command-token-p (first tokens)) (return tokens))
          (t (pop tokens)))))

(defun %collect-points (tokens)
  "Collect leading coordinate points; returns (values POINTS REMAINING). A
Close/RETURN or any non-point ends collection (RETURN is consumed)."
  (let ((points '()) (closed nil))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-token-point token)
           (push (%command-token-point token) points) (pop tokens))
          ((%command-option-p token "c" "close") (setf closed t) (pop tokens) (return))
          (t (return)))))
    (values (nreverse points) tokens closed)))

;;; ARC — 3-point (start, second-on-arc, end) circumscription.

(defun %circumscribe (p1 p2 p3)
  "Center (x y) and radius of the circle through three 2D points, or NIL when
they are collinear."
  (let* ((ax (first p1)) (ay (second p1))
         (bx (first p2)) (by (second p2))
         (cx (first p3)) (cy (second p3))
         (d (* 2.0d0 (+ (* ax (- by cy)) (* bx (- cy ay)) (* cx (- ay by))))))
    (when (> (abs d) 1d-9)
      (let* ((a2 (+ (* ax ax) (* ay ay)))
             (b2 (+ (* bx bx) (* by by)))
             (c2 (+ (* cx cx) (* cy cy)))
             (ux (/ (+ (* a2 (- by cy)) (* b2 (- cy ay)) (* c2 (- ay by))) d))
             (uy (/ (+ (* a2 (- cx bx)) (* b2 (- ax cx)) (* c2 (- bx ax))) d)))
        (values (list ux uy)
                (sqrt (+ (expt (- ax ux) 2) (expt (- ay uy) 2))))))))

(defun %ccw-between-p (a b x)
  "True when angle X lies on the CCW sweep from A to B (all radians)."
  (flet ((norm (v) (mod v (* 2.0d0 pi))))
    (<= (norm (- x a)) (norm (- b a)))))

(defun %norm-angle (a)
  "Angle A (radians) normalised into [0, 2pi), as entget reports an ARC's
50/51 groups."
  (let ((m (mod a (* 2.0d0 pi)))) (if (>= m (* 2.0d0 pi)) 0.0d0 m)))

(defun %arc-entity (host center radius start end)
  (%command-entity
   host
   (list (cons 0 "ARC") (cons 8 (%current-layer-name host))
         (cons 10 (list (first center) (second center) (or (third center) 0.0d0)))
         (cons 40 radius)
         (cons 50 (%norm-angle start)) (cons 51 (%norm-angle end)))))

(defun %point-angle (center p)
  (atan (- (second p) (second center)) (- (first p) (first center))))

(defun %arc-from-center (host center start-point tokens)
  "The Center forms after CENTER and START-POINT: an end point (it only
fixes the end angle; the arc runs CCW), or Angle DEGREES (included angle,
negative = clockwise). Returns the remaining tokens."
  (let ((radius (sqrt (+ (expt (- (first start-point) (first center)) 2)
                         (expt (- (second start-point) (second center)) 2))))
        (a1 (%point-angle center start-point))
        (token (first tokens)))
    (cond
      ((%command-token-point token)
       (pop tokens)
       (%arc-entity host center radius a1 (%point-angle center (%command-token-point token))))
      ((and (%command-option-p token "a" "angle")
            (%command-token-number (second tokens)))
       (let ((included (* (/ pi 180d0) (%command-token-number (second tokens)))))
         (setf tokens (cddr tokens))
         (if (minusp included)
             (%arc-entity host center radius (+ a1 included) a1)
             (%arc-entity host center radius a1 (+ a1 included))))))
    tokens))

(defun %cmd-arc (host tokens)
  "ARC: three points (start, a point on the arc, end) -> an ARC entity with
CCW start/end angles (group 50/51, radians in [0, 2pi)) oriented so the
middle point lies on it. The Center forms -- C center start end|Angle deg,
and start C center end|Angle deg -- are supported too; the other keyword
forms (End, chord Length, Direction, Radius) degrade to record-only."
  (cond
    ((%command-option-p (first tokens) "c" "center" "centre")
     (let ((center (%command-token-point (second tokens)))
           (start (%command-token-point (third tokens))))
       (if (and center start)
           (%arc-from-center host center start (cdddr tokens))
           (rest tokens))))
    ((and (%command-token-point (first tokens))
          (%command-option-p (second tokens) "c" "center" "centre"))
     (let ((start (%command-token-point (first tokens)))
           (center (%command-token-point (third tokens))))
       (if center
           (%arc-from-center host center start (cdddr tokens))
           (cddr tokens))))
    (t
     ;; Three-point ARC: start, a point on the arc, end. Missing points are
     ;; prompted for through the park seam (cadgui-3 slice 3b), so
     ;; (command "_ARC" p1) stays active and asks for the other two.
     (multiple-value-bind (points tokens) (%cmd-collect-points-upto host tokens 3)
       (when (= (length points) 3)
         (destructuring-bind (p1 p2 p3) points
           (multiple-value-bind (center radius) (%circumscribe p1 p2 p3)
             (when center
               (let* ((cx (first center)) (cy (second center))
                      (a1 (atan (- (second p1) cy) (- (first p1) cx)))
                      (a2 (atan (- (second p2) cy) (- (first p2) cx)))
                      (a3 (atan (- (second p3) cy) (- (first p3) cx))))
                 (multiple-value-bind (start end)
                     (if (%ccw-between-p a1 a3 a2) (values a1 a3) (values a3 a1))
                   (%arc-entity host (list cx cy 0.0d0) radius start end)))))))
       tokens))))

(defun %cmd-pline (host tokens)
  "PLINE: vertex points until Close/RETURN -> one LWPOLYLINE. The Arc/Width/
Halfwidth/Length/Undo sub-keywords are consumed (their parameters skipped) so
the polyline still forms through the entered vertices; arc bulges are not
modelled (a straight-segment approximation)."
  (let ((points '()) (closed nil))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-token-point token)
           (push (%command-token-point token) points) (pop tokens))
          ((%command-option-p token "c" "close") (setf closed t) (pop tokens) (return))
          ((%command-option-p token "a" "arc" "l" "line" "u" "undo") (pop tokens))
          ((%command-option-p token "w" "width" "h" "halfwidth")
           (pop tokens)
           (when (%command-token-number (first tokens)) (pop tokens))  ; start
           (when (%command-token-number (first tokens)) (pop tokens))) ; end
          (t (return)))))
    (let ((points (nreverse points)))
      (when (<= 2 (length points))
        (%command-entity
         host
         (append (list (cons 0 "LWPOLYLINE")
                       (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                       (cons 8 (%current-layer-name host))
                       (cons 90 (length points))
                       (cons 70 (if closed 1 0)))
                 (mapcar (lambda (p) (cons 10 (list (first p) (second p)))) points)))))
    tokens))

(defun %cmd-mtext (host tokens)
  "MTEXT: first corner point, an optional opposite corner (its width goes to
group 41), then the text line(s) until RETURN -> an MTEXT entity. The
interactive Height/Justify/Rotation sub-prompts are consumed; height defaults
to the current TEXTSIZE (or 2.5)."
  (let ((point (%command-token-point (first tokens))))
    (unless point (return-from %cmd-mtext tokens))
    (pop tokens)
    (let ((width nil))
      (when (%command-token-point (first tokens))
        (let ((corner (%command-token-point (pop tokens))))
          (setf width (abs (- (first corner) (first point))))))
      ;; consume any sub-keyword + its argument until we reach the text/RETURN
      (loop while (and (stringp (first tokens))
                       (%command-option-p (first tokens)
                                          "h" "height" "j" "justify" "r" "rotation"
                                          "l" "linespacing" "s" "style" "w" "width" "c" "columns")
                       (rest tokens))
            do (pop tokens) (pop tokens))
      (let ((lines '()))
        (loop
          (let ((token (first tokens)))
            (cond ((null tokens) (return))
                  ((equal token "") (pop tokens) (return))
                  ((%plain-string-token token) (push (pop tokens) lines))
                  (t (return)))))
        (let ((height (or (let ((c (ignore-errors (cador-sysvar host "TEXTSIZE"))))
                            (and c (numberp (sysvar-cell-value c))
                                 (plusp (sysvar-cell-value c))
                                 (coerce (sysvar-cell-value c) 'double-float)))
                          2.5d0)))
          (%command-entity
           host
           (append (list (cons 0 "MTEXT")
                         (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                         (cons 8 (%current-layer-name host))
                         (cons 10 (copy-list point)) (cons 40 height)
                         (cons 71 1)
                         (cons 7 (%current-text-style-name host))
                         (cons 1 (format nil "~{~A~^\\P~}" (nreverse lines))))
                   (when (and width (plusp width)) (list (cons 41 width)))))))))
  tokens)

(defun %cmd-wipeout (host tokens)
  "WIPEOUT: boundary points until RETURN -> a WIPEOUT entity carrying the
boundary vertices (group 10 per vertex). The Frames/Polyline keyword forms are
consumed (Polyline additionally swallows its selection)."
  (let ((token (first tokens)))
    (cond
      ((%command-option-p token "f" "frames")
       (pop tokens)
       (when (stringp (first tokens)) (pop tokens))  ; ON/OFF
       (return-from %cmd-wipeout tokens))
      ((%command-option-p token "p" "polyline")
       (pop tokens)
       (return-from %cmd-wipeout (nth-value 1 (%command-selection host tokens))))))
  (multiple-value-bind (points tokens) (%collect-points tokens)
    (when (<= 3 (length points))
      (%command-entity
       host
       (append (list (cons 0 "WIPEOUT")
                     (cons 100 "AcDbEntity") (cons 100 "AcDbWipeout")
                     (cons 8 (%current-layer-name host))
                     (cons 90 (length points)))
               (mapcar (lambda (p) (cons 10 (list (first p) (second p)))) points))))
    tokens))

;;; MIRROR — reflect a selection across a line; optionally erase the source.

(defun %entity-mirror (entity x1 y1 x2 y2)
  "Reflect ENTITY's point groups across the line (x1 y1)-(x2 y2), and flip the
rotation (group 50) of angle-bearing kinds about the line's bearing."
  (let* ((a (- x2 x1)) (b (- y2 y1)) (den (+ (* a a) (* b b))))
    (when (> den 1d-12)
      (%entity-map-point-groups
       entity
       (lambda (p)
         (let* ((px (coerce (first p) 'double-float))
                (py (coerce (second p) 'double-float))
                (vx (- px x1)) (vy (- py y1))
                (factor (/ (+ (* a vx) (* b vy)) den))
                (rx (+ x1 (- (* 2.0d0 a factor) vx)))
                (ry (+ y1 (- (* 2.0d0 b factor) vy))))
           (if (cddr p) (list rx ry (coerce (third p) 'double-float)) (list rx ry)))))
      (when (member (entity-handle-kind entity)
                    '(:text :mtext :attrib :attdef :insert))
        (let ((line-angle (atan b a)))
          (%entity-set-group entity 50
                             (- (* 2.0d0 line-angle)
                                (coerce (or (%entity-group-value entity 50) 0.0d0)
                                        'double-float))))))))

(defun %cmd-mirror (host tokens)
  "MIRROR: object selection, RETURN, two mirror-line points, then the
Delete-source answer (Yes/No; default No). Clones the selection reflected
across the line, erasing the originals when the source is deleted."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((p1 (%command-token-point (first tokens))))
      (when p1
        (pop tokens)
        (let ((p2 (%command-token-point (first tokens))))
          (when p2
            (pop tokens)
            (let* ((delete-source
                     (and (%command-option-p (first tokens) "y" "yes")
                          (progn (pop tokens) t)))
                   (x1 (first p1)) (y1 (second p1))
                   (x2 (first p2)) (y2 (second p2)))
              (when (%command-option-p (first tokens) "n" "no") (pop tokens))
              (dolist (entity entities)
                (let ((clone (%clone-entity-with-run host entity)))
                  (%entity-mirror clone x1 y1 x2 y2)
                  (dolist (handle (%entity-subentity-handles host clone))
                    (let ((sub (cador-find-entity-by-handle host handle)))
                      (when sub (%entity-mirror sub x1 y1 x2 y2)))))
                (when delete-source (%erase-entity-and-run host entity))))))))
    tokens))

;;; INSERT — a block reference.

(defun %insert-next-attribute-value (token attdef)
  "The value for one INSERT attribute, as (values VALUE CONSUME-P). When TOKEN is
a plain, non-command, non-point attribute value it is the VALUE and CONSUME-P is
true (step past it); an empty RETURN token accepts the attdef default and is
consumed; a command, a point, or end of stream leaves the token in place
(CONSUME-P false) so the driven sequence keeps flowing. The default is the
attribute definition's own value (ATTDEF group 1)."
  (let ((default (or (%entity-group-value attdef 1) "")))
    (cond ((null token) (values default nil))
          ((equal token "") (values default t))
          ((%explicit-command-token-p token) (values default nil))
          ((%command-token-point token) (values default nil))
          ((%plain-string-token token) (values token t))
          (t (values default nil)))))

(defun %insert-attrib-with-value (attrib-data value)
  "ATTRIB-DATA (from %attrib-from-attdef, whose group 1 holds the attribute
definition's default) with its group 1 replaced by VALUE."
  (mapcar (lambda (pair)
            (if (and (consp pair) (eql (car pair) 1)) (cons 1 value) pair))
          attrib-data))

(defun %cmd-insert (host tokens)
  "INSERT / -INSERT: block name, insertion point, then optional X/Y/Z scale and
rotation numbers (RETURN-defaults skipped) -> an INSERT entity (group
2/10/41/42/43/50). When the named block carries non-constant attribute
definitions and ATTREQ is on, one ATTRIB subentity is created per attribute
definition (in definition order) and the INSERT's group 66 is set to 1: each
attribute value is read from the next token (an empty RETURN, a following
command, a point, or end of stream accepts the attdef default), the ATTRIB is
transformed to the block placement by %attrib-from-attdef, and a closing SEQEND
ends the run. A block with no attribute definitions gets group 66 = 0 and its
(always-opened) complex run is closed at once, as InsertBlock does; any stray
attribute-value tokens are still swallowed so a driven sequence keeps flowing."
  (let ((name (%plain-string-token (first tokens))))
    (unless (and name (%command-name (first tokens))
                 (not (%command-option-p name "?")))
      (return-from %cmd-insert tokens))
    (pop tokens)
    (let ((point (%command-token-point (first tokens))))
      (unless point (return-from %cmd-insert tokens))
      (pop tokens)
      ;; optional scales + rotation: consume up to three leading numbers,
      ;; skipping RETURN defaults; stop at the first attribute value / command.
      (flet ((next-number (default)
               (cond ((and (stringp (first tokens)) (equal (first tokens) ""))
                      (pop tokens) default)
                     ((%command-token-number (first tokens))
                      (%command-token-number (pop tokens)))
                     (t default))))
        (let* ((xscale (next-number 1.0d0))
               (yscale (next-number xscale))
               (rotation (next-number 0.0d0))
               (attreq (let ((c (ignore-errors (cador-sysvar host "ATTREQ"))))
                         (or (null c) (not (eql (sysvar-cell-value c) 0)))))
               ;; the block's non-constant attribute definitions, instantiated
               ;; only when ATTREQ is on and the block is actually defined
               (attdefs (and attreq (%block-attdefs host name)))
               (rot-radians (* (coerce rotation 'double-float) (/ pi 180.0d0))))
          (%command-entity
           host
           (list (cons 0 "INSERT")
                 (cons 100 "AcDbEntity") (cons 100 "AcDbBlockReference")
                 (cons 8 (%current-layer-name host))
                 (cons 2 name) (cons 10 (copy-list point))
                 (cons 41 (coerce xscale 'double-float))
                 (cons 42 (coerce yscale 'double-float))
                 (cons 43 1.0d0)
                 (cons 50 rot-radians)
                 (cons 66 (if attdefs 1 0))))
          (if attdefs
              ;; one ATTRIB per non-constant attdef, value from the next token
              ;; (RETURN / command / point / EOF -> the attdef default), then a
              ;; SEQEND to close the complex run the INSERT opened.
              (let ((ip (copy-list point))
                    (xs (coerce xscale 'double-float))
                    (ys (coerce yscale 'double-float)))
                (dolist (attdef attdefs)
                  (multiple-value-bind (value consume-p)
                      (%insert-next-attribute-value (first tokens) attdef)
                    (when consume-p (pop tokens))
                    (%command-entity
                     host
                     (%insert-attrib-with-value
                      (%attrib-from-attdef attdef ip xs ys 1.0d0 rot-radians)
                      value))))
                (%command-entity host (list (cons 0 "SEQEND")
                                            (cons 8 (%current-layer-name host)))))
              ;; no attributes: close the run the INSERT always opens (as
              ;; InsertBlock does for an attribute-free block), then swallow any
              ;; stray attribute-value tokens up to RETURN / the next command.
              (progn
                (setf (cador-open-complex-handle host) nil)
                (when attreq
                  (loop
                    (let ((token (first tokens)))
                      (cond ((null tokens) (return))
                            ((equal token "") (pop tokens) (return))
                            ((%explicit-command-token-p token) (return))
                            ((%command-token-point token) (return))
                            ((%plain-string-token token) (pop tokens))
                            (t (return))))))))))))
  tokens)

;;; BASE — the drawing insertion base point (the INSBASE sysvar).

(defun %cmd-base (host tokens)
  "BASE: set the drawing's insertion base point -- the INSBASE sysvar, the point
by which this drawing is grabbed when it is itself INSERTed into another -- from
one point. The default is the current INSBASE; an empty RETURN, a following
command, or end of input keeps it. Mirrors AutoCAD/BricsCAD BASE (prompt
\"Enter base point <current>:\"). Stores a 3D point so group-10 readers see
(X Y Z)."
  (let ((point (%command-token-point (first tokens))))
    (cond (point (pop tokens))
          ((and tokens (equal (first tokens) "")) (pop tokens) (setf point nil))
          ((null tokens) (setf point (%cmd-prompt-point host))))
    (when point
      (cador-set-sysvar host "INSBASE"
                        (list (%num (first point)) (%num (second point))
                              (%num (or (third point) 0.0d0)))))
    tokens))

;;; MINSERT — INSERT plus a rectangular array. One INSERT record carrying the
;;; grid (DXF 70 column count, 71 row count, 44 column spacing, 45 row spacing);
;;; scene-view repeats the block at each cell. A MINSERT array cannot carry
;;; attributes, so group 66 is 0.

(defun %cmd-minsert (host tokens)
  "MINSERT: a block reference arrayed in a grid. Reads the INSERT head (block
name, insertion point, optional X/Y scale and rotation, RETURN-defaults skipped)
then the array (rows, columns, row spacing, column spacing -- each defaulting to
1 / 1 / 0 / 0 on an empty RETURN or end of input). Emits one INSERT entity with
group 70 = columns, 71 = rows, 44 = column spacing, 45 = row spacing; scene-view
repeats the block at each grid cell in the block's own rotated frame. No
attribute modelling (group 66 = 0): a MINSERT array cannot carry attributes."
  (let ((name (%plain-string-token (first tokens))))
    (unless (and name (%command-name (first tokens))
                 (not (%command-option-p name "?")))
      (return-from %cmd-minsert tokens))
    (pop tokens)
    (let ((point (%command-token-point (first tokens))))
      (unless point (return-from %cmd-minsert tokens))
      (pop tokens)
      (flet ((next-number (default)
               (cond ((and (stringp (first tokens)) (equal (first tokens) ""))
                      (pop tokens) default)
                     ((%command-token-number (first tokens))
                      (%command-token-number (pop tokens)))
                     (t default))))
        (let* ((xscale (next-number 1.0d0))
               (yscale (next-number xscale))
               (rotation (next-number 0.0d0))
               (rows (max 1 (round (next-number 1.0d0))))
               (cols (max 1 (round (next-number 1.0d0))))
               (row-sp (next-number 0.0d0))
               (col-sp (next-number 0.0d0))
               (rot-radians (* (coerce rotation 'double-float) (/ pi 180.0d0))))
          (%command-entity
           host
           (list (cons 0 "INSERT")
                 (cons 100 "AcDbEntity") (cons 100 "AcDbBlockReference")
                 (cons 8 (%current-layer-name host))
                 (cons 2 name) (cons 10 (copy-list point))
                 (cons 41 (coerce xscale 'double-float))
                 (cons 42 (coerce yscale 'double-float))
                 (cons 43 1.0d0)
                 (cons 50 rot-radians)
                 (cons 70 cols) (cons 71 rows)
                 (cons 44 (coerce col-sp 'double-float))
                 (cons 45 (coerce row-sp 'double-float))
                 (cons 66 0)))
          ;; close the complex run %command-entity opens for an INSERT (as the
          ;; attribute-free INSERT branch does); a MINSERT owns no subentities.
          (setf (cador-open-complex-handle host) nil)))))
  tokens)

;;; LAYER / LINETYPE — symbol-table maintenance.

(defun %ensure-layer (host name)
  (unless (cador-find-table-record host :layer name)
    (cador-add-table-record
     host (make-symbol-table-record
           :kind :layer :name name
           :data (list (cons 0 "LAYER") (cons 2 name) (cons 70 0)
                       (cons 62 7) (cons 6 "Continuous")))))
  name)

(defun %layer-color-number (token)
  "The ACI number -LAYER's Color option TOKEN names (1-255, or a standard
colour name: red yellow green cyan blue magenta white), or NIL."
  (let ((n (ignore-errors (parse-integer token))))
    (if (and n (<= 1 n 255))
        n
        (let ((i (position (string-left-trim "_" token)
                           '("red" "yellow" "green" "cyan" "blue" "magenta" "white")
                           :test #'string-equal)))
          (and i (1+ i))))))

(defun %apply-layer-state-option (host name option)
  "Apply the -LAYER state OPTION (a lower-case keyword or its abbreviation:
on off f freeze t thaw lo lock u unlock) to layer NAME, if it exists."
  (when (cador-find-table-record host :layer name)
    (let ((flags (or (%layer-record-group host name 70) 0))
          (color (or (%layer-record-group host name 62) 7)))
      (flet ((flag (bit on) (%set-layer-record-group
                             host name 70 (if on (logior flags bit) (logandc2 flags bit)))))
        (cond
          ((member option '("lo" "lock") :test #'string=) (flag 4 t))
          ((member option '("u" "unlock") :test #'string=) (flag 4 nil))
          ((member option '("f" "freeze") :test #'string=) (flag 1 t))
          ((member option '("t" "thaw") :test #'string=) (flag 1 nil))
          ((string= option "off") (%set-layer-record-group host name 62 (- (abs color))))
          ((string= option "on") (%set-layer-record-group host name 62 (abs color))))))))

(defun %layer-lweight-value (token)
  "The DXF group-370 lineweight for a -LAYER LWeight answer TOKEN: a lineweight in
millimetres becomes hundredths of a millimetre (0.30 -> 30), as CHPROP's LWeight does;
Default / ByLayer give the standard -3. NIL when TOKEN is neither."
  (cond ((%command-option-p token "default" "d" "bylayer") -3)
        (t (let ((n (%command-token-number token)))
             (and n (round (* 100 n)))))))

;;; --- -LAYER stAte: named layer-state snapshots -----------------------------
;;;
;;; The vendor LAYERSTATE / LAYERSTATESAVE commands are GUI dialogs with no
;;; command-line arguments; the command-line surface for saving / restoring a
;;; named set of layer settings is -LAYER's stAte option. Save snapshots every
;;; layer record's restorable groups under a name; Restore writes them back onto
;;; the layers that still exist. Stored per document (cador-layer-states); not
;;; persisted to DWG (as the viewport-configuration store is not).

(defparameter *layer-state-groups* '(62 70 6 370 290)
  "The layer-record groups a layer-state snapshot captures and restores: 62 colour
(its sign carries On/Off), 70 flags (freeze bit 1, lock bit 4), 6 linetype, 370
lineweight, 290 plot.")

(defun %layer-state-snapshot (host)
  "An alist (LAYER-NAME . ((GROUP . VALUE) ...)) of every layer record's restorable
groups (*layer-state-groups*), omitting a group a record does not carry."
  (let ((states '()))
    (maphash (lambda (name record)
               (let ((groups '()))
                 (dolist (g *layer-state-groups*)
                   (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) g)))
                                        (symbol-table-record-data record))))
                     (when pair (push (cons g (cdr pair)) groups))))
                 (push (cons name (nreverse groups)) states)))
             (cador-table host :layer))
    states))

(defun %layer-state-save (host name)
  "Save the current layer settings as the layer state NAME (replacing one of the same
name). Returns NAME."
  (setf (gethash name (cador-layer-states host)) (%layer-state-snapshot host))
  name)

(defun %layer-state-restore (host name)
  "Restore layer state NAME: write each saved group back onto the layer record of the
same name that still exists (a layer absent from the saved state keeps its current
settings; a saved layer no longer in the drawing is skipped). Returns NAME, or NIL when
there is no such saved state."
  (let ((state (gethash name (cador-layer-states host))))
    (when state
      (dolist (entry state name)
        (destructuring-bind (layer . groups) entry
          (when (cador-find-table-record host :layer layer)
            (dolist (g groups)
              (%set-layer-record-group host layer (car g) (cdr g)))))))))

(defun %layer-state-delete (host name)
  "Delete the saved layer state NAME. Returns T when one was removed, else NIL."
  (remhash name (cador-layer-states host)))

(defun %cmd-layer-state (host tokens)
  "Handle -LAYER's stAte sub-command: a sub-option (Save / Restore / Delete) and a state
name. Returns the remaining TOKENS. Edit / Name / Import / EXport / ? are not implemented."
  (let ((sub (first tokens)))
    (flet ((name-arg () (and (%plain-string-token (first tokens)) (pop tokens))))
      (cond
        ((%command-option-p sub "sa" "save")
         (pop tokens) (let ((n (name-arg))) (when n (%layer-state-save host n))))
        ((%command-option-p sub "r" "restore")
         (pop tokens) (let ((n (name-arg))) (when n (%layer-state-restore host n))))
        ((%command-option-p sub "d" "delete")
         (pop tokens) (let ((n (name-arg))) (when n (%layer-state-delete host n))))
        (t nil))))
  tokens)

(defun %cmd-layer (host tokens)
  "LAYER / -LAYER: an option loop until RETURN. New/Make create layer records
(Make also sets CLAYER, Set sets CLAYER creating the layer if needed); Color,
Ltype, LWeight (group 370) and Plot (group 290, Plot/Noplot) are applied to the
named layer; the state keywords (On/Off/Freeze/Thaw/Lock/Unlock) are applied too.
stAte Save / Restore / Delete manages named layer-state snapshots (%cmd-layer-state).
TRansparency, MATerial and the ? listing are consumed. Comma-separated name
lists are honoured (New/Off/... accept them)."
  (flet ((names (token) (%split-string-on #\, token)))
    (loop
      (let ((token (first tokens)))
        (cond
          ((null tokens) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-option-p token "n" "new")
           (pop tokens)
           (when (%plain-string-token (first tokens))
             (mapc (lambda (n) (%ensure-layer host n)) (names (pop tokens)))))
          ((%command-option-p token "m" "make")
           (pop tokens)
           (when (%plain-string-token (first tokens))
             (let ((n (pop tokens))) (%ensure-layer host n)
               (cador-set-sysvar host "CLAYER" n))))
          ((%command-option-p token "s" "set")
           (pop tokens)
           (when (%plain-string-token (first tokens))
             (let ((n (pop tokens))) (%ensure-layer host n)
               (cador-set-sysvar host "CLAYER" n))))
          ((%command-option-p token "c" "color" "colour")
           (pop tokens)
           (let* ((color (and (%plain-string-token (first tokens)) (pop tokens)))
                  (who (and (%plain-string-token (first tokens)) (pop tokens)))
                  (aci (and color (%layer-color-number color))))
             (when who
               (dolist (n (names who))
                 (%ensure-layer host n)
                 (when aci
                   ;; An OFF layer stays off: its colour keeps the minus sign.
                   (let ((old (or (%layer-record-group host n 62) 7)))
                     (%set-layer-record-group host n 62 (if (minusp old) (- aci) aci))))))))
          ((%command-option-p token "l" "ltype" "linetype")
           (pop tokens)
           (let ((lt (and (%plain-string-token (first tokens)) (pop tokens)))
                 (who (and (%plain-string-token (first tokens)) (pop tokens))))
             (when who
               (dolist (n (names who))
                 (%ensure-layer host n)
                 ;; The linetype name is stored on the layer record (group 6),
                 ;; as CHPROP's Ltype property does on an entity.
                 (when lt (%set-layer-record-group host n 6 lt))))))
          ((%command-option-p token "lw" "lweight" "lineweight")
           (pop tokens)
           (let ((lw (and (%plain-string-token (first tokens)) (pop tokens)))
                 (who (and (%plain-string-token (first tokens)) (pop tokens))))
             (when who
               (let ((val (and lw (%layer-lweight-value lw))))
                 (dolist (n (names who))
                   (%ensure-layer host n)
                   ;; The lineweight is stored on the layer record (group 370),
                   ;; in 1/100 mm, as CHPROP's LWeight does on an entity.
                   (when val (%set-layer-record-group host n 370 val)))))))
          ;; The state options change the named layers' group 70 / 62 as
          ;; AutoCAD does: Freeze/Thaw bit 1, LOck/Unlock bit 4, OFF/ON the
          ;; sign of the colour (layer-record-entmod-and-layer-lock;
          ;; AutoCAD 2022 measured -LAYER _LOck setting bit 4).
          ((%command-option-p token "on" "off" "f" "freeze" "t" "thaw"
                                    "lo" "lock" "u" "unlock")
           (let ((option (string-downcase (string-left-trim "_." (pop tokens)))))
             (when (%plain-string-token (first tokens))
               (dolist (n (names (pop tokens)))
                 (%apply-layer-state-option host n option)))))
          ((%command-option-p token "p" "plot")
           (pop tokens)
           ;; -LAYER Plot: a Plot / Noplot preference then a name list -> group 290
           ;; (1 = plottable, 0 = not) on each layer record.
           (let* ((pref (and (%plain-string-token (first tokens)) (pop tokens)))
                  (who (and (%plain-string-token (first tokens)) (pop tokens)))
                  (plottable (and pref
                                  (cond ((%command-option-p pref "p" "plot" "y" "yes") 1)
                                        ((%command-option-p pref "n" "no" "noplot") 0)
                                        (t nil)))))
             (when who
               (dolist (n (names who))
                 (%ensure-layer host n)
                 (when plottable (%set-layer-record-group host n 290 plottable))))))
          ((%command-option-p token "state")
           ;; stAte Save / Restore / Delete <name> -- named layer-state snapshots.
           ;; Matched by the full word: "s" is Set and "a" is the ? listing.
           (pop tokens)
           (setf tokens (%cmd-layer-state host tokens)))
          ((%command-option-p token "a" "?")
           (pop tokens)
           (when (%plain-string-token (first tokens)) (pop tokens)))
          (t (return)))))
    tokens))

(defun %cmd-reinit (host tokens)
  "REINIT: re-initialise. The vendors' REINIT reloads the program-parameters
(PGP / command-alias) file after it has been edited; clautolisp has no
digitizer or I/O port to re-initialise, so the one effect it models is that
reload -- it resets the session command-alias table to the specified
(embedded, locale- and dialect-selected) one, discarding any aliases a prior
CLAL-LOAD-PGP installed. Takes no command input (a dialog in the vendors); any
tokens present are left for the next command."
  (setf (host-command-aliases host) :specified)
  tokens)

(defun %cmd-linetype (host tokens)
  "LINETYPE / -LINETYPE: Load creates an :ltype record (its definition file is
ignored — cador has none); Set sets CELTYPE; Create is consumed. The loop
ends at RETURN."
  (loop
    (let ((token (first tokens)))
      (cond
        ((null tokens) (return))
        ((equal token "") (pop tokens) (return))
        ((%command-option-p token "l" "load")
         (pop tokens)
         (when (%plain-string-token (first tokens))
           (let ((n (pop tokens)))
             (unless (cador-find-table-record host :ltype n)
               (cador-add-table-record
                host (make-symbol-table-record
                      :kind :ltype :name n
                      :data (list (cons 0 "LTYPE") (cons 2 n) (cons 70 0)
                                  (cons 3 "") (cons 72 65) (cons 73 0)
                                  (cons 40 0.0d0)))))
             (when (%plain-string-token (first tokens)) (pop tokens))))) ; file
        ((%command-option-p token "s" "set")
         (pop tokens)
         (when (%plain-string-token (first tokens))
           (cador-set-sysvar host "CELTYPE" (pop tokens))))
        ((%command-option-p token "c" "create")
         (pop tokens)
         (when (%plain-string-token (first tokens)) (pop tokens)))
        (t (return)))))
  tokens)

(defun %cmd-recognised-noop (host tokens)
  "ZOOM / UCS / PEDIT / BREAK / BROWSER / SHELL: recognised so the dispatch
keeps flowing, but with no model-space effect. ZOOM/UCS are viewport/coordinate
context (cador is model-only, WCS); BROWSER/SHELL launch external processes
(no-ops headless); PEDIT/BREAK are edit paths whose geometry is deferred
(schms-call-inventory §9). Swallows the command's remaining input line."
  (declare (ignore host))
  (%consume-through-return tokens))

;;; --- The command table --------------------------------------------
;;;
;;; Command name -> handler (HOST TOKENS) -> remaining TOKENS. Each
;;; spelling is registered explicitly: a leading "-" names a distinct
;;; console form, never a modifier (see %COMMAND-NAME). On this TUI-only
;;; host a dialog command and its "-" console form project onto the same
;;; console grammar, so both spellings run one handler.

(defvar *cador-commands* (make-hash-table :test #'equal)
  "Upcased command name -> handler function (HOST TOKENS) returning the
tokens it did not consume.")

(defun define-cador-command (names handler)
  "Register HANDLER under every spelling in NAMES (a string or a list)."
  (dolist (name (if (listp names) names (list names)))
    (setf (gethash (string-upcase name) *cador-commands*) handler))
  names)

(defun cador-command-names ()
  "Every command name the engine runs or recognises, sorted."
  (sort (loop for name being the hash-keys of *cador-commands* collect name)
        #'string<))

(defun cador-command-name (token)
  "The normalized (upcased, \"_\"/\".\"-stripped) command name of TOKEN, or NIL
when TOKEN reads as data (a number, a point, RETURN, PAUSE) rather than a command
name. The public face of %command-name, for a command-line front end that must
tell a command name from a typed lisp value."
  (%command-name token))

(defun cador-known-command-p (token)
  "True when TOKEN names a command the engine knows (so a command-line front end
should dispatch it as a command, not evaluate it as a lisp symbol)."
  (let ((name (%command-name token)))
    (and name (gethash name *cador-commands*) t)))

;;; QUIT / EXIT -- a host TERMINATION REQUEST, never a process exit here. The
;;; handler runs on a cador command thread (in a GUI host, a DOCUMENT thread),
;;; where exiting the process would fault the UI thread; so it only calls
;;; HOST-REQUEST-EXIT, and the host routes the actual quit to its own main thread.
(defvar *cador-exit-hook* nil
  "NIL, or a function (HOST SAVE) a host may install globally so HOST-REQUEST-EXIT
can perform the termination it is asked for. Consulted only as a fallback: prefer
the per-host CADOR-EXIT-HOOK slot, which (living on the shared host object) is seen
from every document thread, whereas this special's global value is not reliably
seen across the context threads bordeaux-threads spawns.")

(defmethod host-request-exit ((host cador) save)
  "Record the exit request on the host (CADOR-EXIT-REQUESTED) and, if an interactive
host installed an exit hook (the per-host CADOR-EXIT-HOOK slot, else the global
*CADOR-EXIT-HOOK*), call it to carry the quit out. Returns nil; never terminates the
calling thread."
  (setf (cador-exit-requested host) (or save :prompt))
  (let ((hook (or (cador-exit-hook host) *cador-exit-hook*)))
    (when hook (funcall hook host save)))
  nil)

(defun %quit-modified-documents (host)
  "The open documents (KEY . DRAWING) whose drawing has unsaved changes (DBMOD > 0)."
  (remove-if-not (lambda (kd) (plusp (clautolisp.drawing:drawing-dbmod (cdr kd))))
                 (cador-documents host)))

(defun %quit-save-drawing (host drawing)
  "Save DRAWING for a save-on-quit. A titled drawing goes to its own file; an
UNTITLED one asks for a path (host-getstring -- the console / command-line file
query; the GUI renders this as a dialog when FILEDIA is on, slice 4b). Returns T
when it saved, NIL when no path was supplied (treated as not saved)."
  (let ((path (clautolisp.drawing:drawing-path drawing)))
    (cond
      (path (cador-save-drawing host drawing (namestring path)) t)
      (t (let* ((answer (let ((*cador-read-file* t))
                          (host-getstring host "Save drawing as: ")))
                (name (and answer (string-trim '(#\Space #\Tab #\Return)
                                               (clautolisp.autolisp-runtime:autolisp-string-value answer)))))
           (cond
             ((and name (plusp (length name)))
              (cador-save-drawing host drawing name) t)
             (t nil)))))))

(defun %cmd-quit (host tokens)
  "QUIT / EXIT: request that the host terminate, first dealing with unsaved
drawings. Consumes an optional leading disposition token:
  _N / N / No   -> discard every modified drawing, exit;
  _Y / Y / Yes  -> save every modified drawing, exit;
  RETURN / none -> for each modified drawing prompt (host-getkword)
                   \"Save changes to NAME? [Yes/No/Cancel]\": Yes saves, No
                   discards, Cancel ABORTS the quit (host-request-exit is not
                   called). A session with no modified drawing exits at once.
The actual termination is HOST-REQUEST-EXIT (posted to the host's own thread)."
  (let* ((tok    (first tokens))
         (nosave (%command-option-p tok "n" "no"))
         (save   (%command-option-p tok "y" "yes")))
    (when (or nosave save (equal tok "")) (pop tokens))
    (cond
      (nosave (host-request-exit host :nosave))
      (save
       (dolist (kd (%quit-modified-documents host)) (%quit-save-drawing host (cdr kd)))
       (host-request-exit host :save))
      (t
       (let ((cancelled nil))
         (dolist (kd (%quit-modified-documents host))
           (host-initget host 0 '("Yes" "No" "Cancel"))
           (let* ((kw  (host-getkword
                        host (format nil "Save changes to ~A? [Yes/No/Cancel] "
                                     (clautolisp.drawing:drawing-name (cdr kd)))))
                  (ans (and kw (clautolisp.autolisp-runtime:autolisp-string-value kw))))
             (cond
               ((and ans (string-equal ans "Cancel")) (setf cancelled t) (return))
               ((and ans (string-equal ans "Yes"))    (%quit-save-drawing host (cdr kd)))
               (t nil))))                              ; No / no answer -> discard it
         (unless cancelled (host-request-exit host :prompt))))))
  nil)

(define-cador-command '("QUIT" "EXIT") '%cmd-quit)

(define-cador-command "LINE"   '%cmd-line)
(define-cador-command "CIRCLE" '%cmd-circle)
(define-cador-command "TEXT"   '%cmd-text)
(define-cador-command "DONUT"  '%cmd-donut)
(define-cador-command "SOLID"  '%cmd-solid)
(define-cador-command "ERASE"  '%cmd-erase)
(define-cador-command "MOVE"   '%cmd-move)
(define-cador-command "COPY"   '%cmd-copy)
(define-cador-command "ROTATE" '%cmd-rotate)
(define-cador-command '("BLOCK" "-BLOCK") '%cmd-block)
;; The 14 SCHMS-driven commands (schms-call-inventory section 9).
(define-cador-command "ARC"     '%cmd-arc)
(define-cador-command "PLINE"   '%cmd-pline)
(define-cador-command "MTEXT"   '%cmd-mtext)
(define-cador-command "WIPEOUT" '%cmd-wipeout)
(define-cador-command "MIRROR"  '%cmd-mirror)
(define-cador-command '("INSERT" "-INSERT")     '%cmd-insert)
(define-cador-command '("BASE" "-BASE")         '%cmd-base)
(define-cador-command '("MINSERT" "-MINSERT")   '%cmd-minsert)
(define-cador-command '("ATTDEF" "-ATTDEF")     '%cmd-attdef)
(define-cador-command '("RENAME" "-RENAME")     '%cmd-rename)
(define-cador-command '("PURGE" "-PURGE")       '%cmd-purge)
(define-cador-command '("LAYER" "-LAYER")       '%cmd-layer)
(define-cador-command '("LINETYPE" "-LINETYPE") '%cmd-linetype)
;; REINIT reloads the command-alias (PGP) table (its only clautolisp effect).
(define-cador-command "REINIT" '%cmd-reinit)
;; Recognised, but model-only no-ops (viewport / coordinate context /
;; external process / deferred edit): consume the input line and keep
;; flowing.
(define-cador-command '("ZOOM" "UCS" "BROWSER" "SHELL")
                      '%cmd-recognised-noop)
;; Core-now commands (alref Phase 4 S1) whose subject the headless model
;; does not hold: a palette or dialog (PROPERTIES, MLSTYLE), raster /
;; PDF underlay / online-map / point-cloud data (IMAGE*, CLIPIT, PDFCLIP,
;; -PDFIMPORT, GEOMAPIMAGE*, POINTCLOUDCROP) and freehand pointer input
;; (SKETCH). Recognised, so a driven sequence keeps flowing.
(define-cador-command '("PROPERTIES" "MLSTYLE"
                        "IMAGEADJUST" "IMAGECLIP" "IMAGEEDIT" "CLIPIT"
                        "PDFCLIP" "-PDFIMPORT"
                        "GEOMAPIMAGE" "GEOMAPIMAGEUPDATE" "POINTCLOUDCROP"
                        "SKETCH")
                      '%cmd-recognised-noop)
;; S2: draw order (DRAWORDER, TEXTTOFRONT, HATCHTOBACK, CDORDER) is
;; display state, and TRANSPARENCY toggles a raster image's background --
;; neither is held by the headless model.
(define-cador-command '("DRAWORDER" "TEXTTOFRONT" "HATCHTOBACK" "CDORDER"
                        "TRANSPARENCY")
                      '%cmd-recognised-noop)

(defun %execute-command-tokens (host tokens)
  "Interpret TOKENS — one HOST-COMMAND call's normalized sequence —
executing the drawing commands the engine knows, and the LISP commands
registered with vlax-add-cmd; the first unknown command name stops
interpretation (the sequence stays recorded on the command log either way).
An engine command never signals (a CAD rejects bad input to COMMAND without a
LISP error); a LISP command's own errors propagate. An engine command that
fails, and an unknown command, are reported on the console with a `; cador:'
notice (subject to CMDECHO, as the echo is) instead of vanishing: either is
clautolisp declining what the program asked for (cador-4 slice 4)."
  (loop while tokens
        do (let* ((refused (%bare-international-name host (first tokens)))
                  (name (%resolve-command-name host (%command-name (first tokens))))
                  (handler (and name (not refused) (gethash name *cador-commands*)))
                  (lisp (and name (not refused) (not handler)
                             (%registered-lisp-command host name))))
             ;; undo.lisp: a top-level command is one undo step.
             (when (and (or handler lisp) (zerop *cador-command-nesting*))
               (funcall 'cador-undo-record-command host name))
             ;; Reactor command events fire per command, to editor and command
             ;; reactors alike, with the command name -- the AutoCAD convention
             ;; (:VLR-commandWillStart before, :VLR-commandEnded on success,
             ;; :VLR-commandFailed on failure; measured probe-activex-reactors
             ;; 20261223T080555Z; clautolisp-activex-reactor-divergences #6).
             (cond (handler
                    (clautolisp.autolisp-runtime:notify-command-will-start name)
                    (multiple-value-bind (rest ok)
                        (handler-case (values (let ((*cador-command-nesting*
                                                      (1+ *cador-command-nesting*)))
                                                (funcall handler host (rest tokens)))
                                              t)
                          (error (condition)
                            (%command-notice host "~A failed: ~A" name condition)
                            (values nil nil)))
                      (if ok
                          (clautolisp.autolisp-runtime:notify-command-ended name)
                          (clautolisp.autolisp-runtime:notify-command-failed name))
                      (unless ok (return))
                      (setf tokens rest)))
                   ;; A LISP command: its own errors are the program's to see;
                   ;; commandFailed still fires on a non-local exit.
                   (lisp (clautolisp.autolisp-runtime:notify-command-will-start name)
                         (let ((lisp-ok nil))
                           (unwind-protect
                                (progn
                                  (setf tokens (let ((*cador-command-nesting*
                                                      (1+ *cador-command-nesting*)))
                                                 (%run-lisp-command host lisp (rest tokens))))
                                  (setf lisp-ok t))
                             (if lisp-ok
                                 (clautolisp.autolisp-runtime:notify-command-ended name)
                                 (clautolisp.autolisp-runtime:notify-command-failed name)))))
                   (refused
                    (%command-notice host "unknown command ~A (its name here is ~A; ~
                                           _~A forces the international name)"
                                     name refused name)
                    (return))
                   (t
                    (when name (%command-notice host "unknown command ~A" name))
                    (return)))))
  nil)

(defun %bare-international-name (host token)
  "The local name of the engine command TOKEN names in its international
form WITHOUT the _ prefix, when the session's locale calls that command
otherwise (\"LINE\" under fr_FR -> \"LIGNE\"); NIL when TOKEN is accepted.

Measured on BricsCAD V27.1.05 fr_FR (2026-12-13,
deferred-aliases-more-locales): (command \"LINE\" ...) draws nothing
\(\"Impossible de reconnaître la commande\"), (command \"_LINE\" ...) and
\(command \"LIGNE\" ...) draw the line; on V27.1.07 en_US, LINE draws and
LIGNE does not. A bare name is read as a local name: an international one
is refused where its local name is another word (pjb, 2026-12-13: programs
use _LINE, not LINE, under fr_FR). Accepted: a _-prefixed token, a command
named alike in both languages (ZOOM), a command the locale's GETCNAME table
does not hold, a local name, a keyboard alias, a LISP command."
  (let ((name (%command-name token)))
    (and name
         (not (find #\_ token :end (or (position-if-not (lambda (c) (find c "._")) token)
                                       (length token))))
         (gethash name *cador-commands*)
         (not (%registered-lisp-command host name))
         ;; NAME is not itself the local name of some command
         (null (ignore-errors (host-getcname host name)))
         (let ((local (ignore-errors
                       (host-getcname host (concatenate 'string "_" name)))))
           (and (stringp local)
                (not (string-equal local name))
                local)))))

(defun %command-notice (host control &rest arguments)
  "Print `; cador: <message> -- the rest of the command sequence is ignored.'
on HOST's console when the command echo is on."
  (let ((sink (cador-prompt-output host)))
    (when (%cador-cmdecho-on-p host)
      (cador-console-write
       host sink
       (format nil "; cador: ~? -- the rest of the command sequence is ignored.~%"
               control arguments)
       :fresh-line t))))

(defun %resolve-command-name (host name)
  "NAME -- a command token's name, upcased, its . and _ prefixes stripped --
as the engine knows it: NAME itself when the engine or a LISP command has it;
else the command a keyboard alias of the session stands for
\(HOST-COMMAND-ALIASES: \"L\" -> \"LINE\", \"LIGNE\" under fr_FR); a local
command name, NAME or the alias's, goes to its international one through
GETCNAME (\"LIGNE\" -> \"LINE\"). NAME unchanged when none of them is a
command (the caller reports it unknown); NIL stays NIL.

Measured on BricsCAD V27.1.07 en_US and V27.1.05 fr_FR (2026-12-13,
deferred-aliases-more-locales): COMMAND, COMMAND-S and VL-CMDF accept a
keyboard alias as the command name, bare or prefixed (\"L\", \"_L\", \"._L\",
\"C\", \"REC\"), and the local name (\"LIGNE\" under fr_FR); an alias is not
a GETCNAME name (GETCNAME of \"L\" is nil)."
  (flet ((known-p (n)
           (or (gethash n *cador-commands*) (%registered-lisp-command host n)))
         (international (n)
           (let ((other (ignore-errors (host-getcname host n))))
             (and (stringp other)
                  (> (length other) 1)
                  (char= #\_ (char other 0))
                  (string-upcase (subseq other 1))))))
    (if (or (null name) (known-p name))
        name
        (let* ((aliased (cdr (assoc name (ignore-errors (host-command-aliases host))
                                    :test #'string-equal)))
               (target (and (stringp aliased)
                            (string-upcase (string-left-trim "._" aliased))))
               (local (or target name))
               (international (international local)))
          (cond ((and target (known-p target)) target)
                ((and international (known-p international)) international)
                (t name))))))

(defun %registered-lisp-command (host name)
  "The function of the LISP command NAME registered with vlax-add-cmd (by
its global or local name), or NIL. As on the vendors, a C: function is a
command for COMMAND only once registered."
  (loop for entry in (cador-registered-commands host)
        when (and (eq (first entry) :cmd)
                  (or (string-equal name (second entry))
                      (string-equal name (third entry))))
          return (fourth entry)))

(defun %run-lisp-command (host function tokens)
  "Run the LISP command FUNCTION with TOKENS as its pending input (its
get* / entsel / ssget calls consume them); return the tokens it left, which
go on as further commands."
  (let ((saved (cador-pending-input host))
        (*cador-in-lisp-command* t))
    (setf (cador-pending-input host) tokens)
    (unwind-protect
         (progn
           (clautolisp.autolisp-runtime:call-autolisp-function
            (clautolisp.autolisp-runtime:resolve-autolisp-function-designator function))
           (cador-pending-input host))
      (setf (cador-pending-input host) saved))))

(defmethod host-command-log ((host cador))
  (reverse (cador-command-log host)))
