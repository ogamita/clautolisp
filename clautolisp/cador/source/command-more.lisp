;;;; command-more.lisp -- SELECT, OOPS, -WBLOCK, ATTSYNC, SCALETEXT, JUSTIFYTEXT, -UNITS, FILL, QTEXT,
;;;; REGENAUTO, UCSICON, DELAY and AUDIT.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-more-commands.lsp, -2.lsp, -3.lsp.

(in-package #:clautolisp.cador)

(defun %cmd-select (host tokens)
  "SELECT: what is selected is the previous selection."
  (nth-value 1 (%command-selection host tokens)))

(defun %cmd-qselect (host tokens)
  "QSELECT: build the implied (pickfirst) selection from a property filter.
The products' Quick Select is a GUI dialog; clautolisp is headless, so QSELECT
takes the filter on the command line:
  QSELECT <type> [<property> <value>] [Exclude] [Append]
<type> is a DXF entity type (LINE, CIRCLE, INSERT, ...) or * / ALL for any type;
<property> is Layer, Color, LType or Name (the block name of an INSERT) with its
value. The matching graphical objects of the current space become the implied
(pickfirst) selection -- what the dialog's Apply does. Exclude (or X) takes the
complement -- every object that does NOT match -- as the dialog's 'Exclude from
new selection set' does; Append (or A) unions the result with the current
pickfirst set ('Append to current selection set'). The count is echoed under
CMDECHO."
  (let ((type (first tokens))
        (filter '())
        (exclude nil)
        (append nil))
    (cond
      ((or (null type) (%note-input-end type)) (return-from %cmd-qselect tokens))
      (t (pop tokens)
         (unless (or (equal type "") (string= type "*") (string-equal type "ALL"))
           (push (cons 0 (string-upcase type)) filter))))
    (let ((prop (first tokens)))
      (when (and (stringp prop) (not (%note-input-end prop)) (not (equal prop "")))
        (let ((group (cond ((%command-option-p prop "la" "layer") 8)
                           ((%command-option-p prop "c" "color" "colour") 62)
                           ((%command-option-p prop "lt" "ltype" "linetype") 6)
                           ((%command-option-p prop "n" "name") 2))))
          (when group
            (pop tokens)
            (let ((value (first tokens)))
              (when (and (stringp value) (not (%note-input-end value)) (not (equal value "")))
                (pop tokens)
                (push (cons group
                            (if (= group 62)
                                (or (ignore-errors (round (%num value))) value)
                                value))
                      filter)))))))
    ;; Trailing apply-mode keywords, in any order.
    (loop for k = (first tokens)
          while (and (stringp k) (not (%note-input-end k)) (not (equal k ""))
                     (or (%command-option-p k "x" "exclude")
                         (%command-option-p k "a" "append")))
          do (if (%command-option-p k "x" "exclude") (setf exclude t) (setf append t))
             (pop tokens))
    (let* ((filter (nreverse filter))
           (space (remove-if-not (lambda (e) (%in-active-space-p host e))
                                 (reverse (%selectable-entities host))))
           (matching (remove-if-not (lambda (e) (or (null filter)
                                                    (entity-matches-filter-p e filter)))
                                    space))
           (result (if exclude
                       (remove-if (lambda (e) (member e matching)) space)
                       matching)))
      (when append
        (let ((current (and (cador-pickfirst host)
                            (pickset-members (cador-pickfirst host)))))
          (setf result (append result
                               (remove-if (lambda (e) (member e result)) current)))))
      (setf (cador-pickfirst host) (make-pickset :members result))
      (when (%cador-cmdecho-on-p host)
        (%say "~D object~:P selected." (length result)))))
  tokens)

(defun %cmd-oops (host tokens)
  "OOPS: bring back what the last ERASE, -BLOCK or -WBLOCK took away."
  (let ((back '()))
    (dolist (handle (cador-oops-handles host))
      (let ((entity (clautolisp.drawing:find-entity (cador-active-drawing host) handle :include-deleted t)))
        (when (and entity (entity-handle-deleted-p entity))
          (cond ((member (entity-handle-kind entity) '(:attrib :vertex :seqend))
                 (setf (entity-handle-deleted-p entity) nil))
                (t (funcall '%leaders-of-note host entity nil)
                   (%set-entity-erased entity nil)
                   (push entity back))))))
    (funcall '%hatches-after-oops host (nreverse back)))
  tokens)

;;; --- -WBLOCK -------------------------------------------------------------------------------------------

(defun %write-block-file (host path source source-name base)
  "Write a drawing to PATH with what is in the block SOURCE-NAME of the drawing SOURCE; BASE goes to its origin."
  (let ((new (cador-prepare-document-drawing host (make-drawing :name (file-namestring path)))))
    (%call-in-drawing
     host new
     (lambda ()
       ;; the references without what they loaded
       (%call-without-loaded-contents
        host source (lambda () (%copy-block-contents host "*Model_Space" source source-name)))
       (let ((*pending-modified-entities* '()))
         (dolist (handle (%block-entity-handles host "*Model_Space"))
           (%move-entity host (cador-find-entity-by-handle host handle) base)))))
    (cador-save-drawing host new path)))

(defun %selected-only (host entities)
  "A copy of the current drawing where only ENTITIES are left in the current space."
  (let ((copy (clautolisp.drawing:copy-drawing (cador-active-drawing host))) (handles (make-hash-table :test #'equalp)))
    (dolist (entity entities)
      (setf (gethash (entity-handle-id entity) handles) t)
      (dolist (handle (%entity-subentity-handles host entity)) (setf (gethash handle handles) t)))
    (clautolisp.drawing:do-entities (entity copy)
      (when (and (clautolisp.drawing:graphical-entity-p entity) (%in-active-space-p host entity)
                 ;; the contents of the blocks stay
                 (or (null (entity-handle-block entity))
                     (clautolisp.drawing:layout-block-name-p (entity-handle-block entity)))
                 (not (gethash (entity-handle-id entity) handles)))
        (setf (entity-handle-deleted-p entity) t)))
    copy))

(defun %purged-copy (host)
  "A copy of the current drawing without the blocks, layers and styles that nothing uses."
  (let ((copy (clautolisp.drawing:copy-drawing (cador-active-drawing host))) (ids (cador-live-collection-ids host)))
    (%call-in-drawing host copy
                      (lambda ()
                        ;; the ActiveX objects are those of the current drawing
                        (setf (cador-live-collection-ids host) (make-hash-table :test #'equalp))
                        (unwind-protect (%document-purge-all host)
                          (setf (cador-live-collection-ids host) ids))))
    copy))

(defun %cmd-wblock (host tokens)
  "-WBLOCK: the file; Yes when it is there; then a block, = for the one of the name of the file, * for the whole
drawing, or RETURN, the base point and a selection, which is erased."
  (let* ((file (and (not (%note-input-end (first tokens))) (%text-token (first tokens))
                    (substitute #\/ #\\ (pop tokens))))
         (path (and file (plusp (length file))
                    (if (%drawing-type (%file-base file)) file (concatenate 'string file ".dwg")))))
    (unless path (return-from %cmd-wblock tokens))
    (when (and (probe-file path)
               (or (%note-input-end (first tokens)) (not (%yes-answer-p (pop tokens)))))
      (return-from %cmd-wblock tokens))
    (loop
      (let ((token (first tokens)))
        (cond
          ((or (null tokens) (%note-input-end token)) (return))
          ((equal token "")
           (pop tokens)
           (let ((base (%command-token-point (first tokens))))
             (unless base (return))
             (pop tokens)
             (multiple-value-bind (entities rest) (%command-selection host tokens)
               (setf tokens rest)
               ;; not before the selection has ended: the file would be there when it goes on
               (when (and entities (not (%input-ended-early-p)))
                 (%write-block-file host path (%selected-only host entities)
                                    (if (%in-model-space-p host) "*Model_Space" "*Paper_Space")
                                    (if *command-ucs*
                                        (%frame-inverse (cons base (rest *command-ucs*)))
                                        (%translation (- (first base)) (- (second base)) (- (third base)))))
                 (%note-erased-entities host entities)
                 (dolist (entity entities) (%erase-entity-and-run host entity))))
             (return)))
          ((equal token "*")
           (pop tokens)
           (cador-save-drawing host (%purged-copy host) path)
           (return))
          ((not (%text-token token)) (return))
          (t (pop tokens)
             (let* ((name (if (equal token "=") (pathname-name path) token))
                    (header (clautolisp.drawing:find-block (cador-active-drawing host) name))
                    (base (and header (funcall '%block-base host name))))
               ;; a name that is not there is asked again
               (when header
                 (%write-block-file host path (cador-active-drawing host) name
                                    (if (consp base)
                                        (%translation (- (first base)) (- (second base)) (- (or (third base) 0.0d0)))
                                        (%translation 0.0d0 0.0d0 0.0d0)))
                 (return))
               (%note-refused-input "~A, no block of the drawing" name))))))
    tokens))

;;; --- ATTSYNC -------------------------------------------------------------------------------------------

(defun %synchronized-attribute (host insert attdef value base)
  "The groups of the attribute that ATTDEF makes in INSERT, with VALUE."
  (declare (ignore host))
  (flet ((number (code default) (let ((n (%entity-group-value insert code))) (if (realp n) (coerce n 'double-float) default))))
    (append (let ((placement (list (%entity-group-value insert 10) (number 41 1.0d0) (number 42 1.0d0) (number 43 1.0d0)
                                   (number 50 0.0d0) base)))
              (apply '%with-lines-of-definition (apply #'%attrib-from-attdef attdef placement) attdef value placement))
            (loop for code in '(6 41 51 62 370)
                  for group = (%entity-group-value attdef code) when group collect (cons code group)))))

(defun %synchronize-insert (host insert)
  "Make the attributes of INSERT those of its block; one with the tag of a definition keeps its value."
  (let* ((drawing (cador-active-drawing host)) (name (%entity-group-value insert 2)) (id (entity-handle-id insert))
         (base (funcall '%block-base host name))
         (parts (%entity-parts host insert))
         (end (find :seqend parts :key #'entity-handle-kind))
         (old (remove end parts))
         (run '()))
    (dolist (attdef (%block-attdefs host name))
      (let* ((tag (%entity-group-value attdef 2))
             (there (find-if (lambda (entity) (equalp tag (%entity-group-value entity 2))) old))
             (data (append (%synchronized-attribute host insert attdef
                                                    (if there
                                                        (funcall '%attribute-text (entity-handle-data there))
                                                        (funcall '%attribute-text (entity-handle-data attdef)))
                                                    base)
                           (list (cons 330 id)))))
        (if there
            (setf (entity-handle-data there)
                  (append (loop for pair in data
                                collect (if (eql 0 (car pair)) pair (copy-tree pair)))
                          (let ((handle (assoc 5 (entity-handle-data there)))) (and handle (list handle)))))
            (setf there (clautolisp.drawing:add-entity drawing (%normalise-text-alignment data)
                                                       :block (entity-handle-block insert))))
        (setf old (remove there old))
        (push there run)))
    (dolist (gone old) (setf (entity-handle-deleted-p gone) t))
    (when (and run (null end))
      (setf end (clautolisp.drawing:add-entity drawing (list (cons 0 "SEQEND") (cons 8 (%entity-layer-name insert))
                                                             (cons 330 id))
                                               :block (entity-handle-block insert))))
    (cond (run (%entity-set-group insert 66 1))
          (t (when end (setf (entity-handle-deleted-p end) t))
             (setf (entity-handle-data insert) (remove 66 (entity-handle-data insert) :key #'car))))
    ;; they follow the insert, in the order of the definitions
    (when run
      (let* ((keys (mapcar #'%creation-key (cons end run)))
             (order (remove-if (lambda (key) (member key keys :test #'equal))
                               (clautolisp.drawing:drawing-creation-order drawing)))
             (place (member (%creation-key insert) order :test #'equal)))
        (setf (clautolisp.drawing:drawing-creation-order drawing)
              (append (ldiff order place) keys place))))
    (%note-entity-modified insert)))

(defun %creation-key (entity) (entity-handle-id entity))

(defun %cmd-attsync (host tokens)
  "ATTSYNC: Name and a block, or Select, an insert of it and Yes."
  (let ((name nil) (drawing (cador-active-drawing host)))
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return))
              ((%command-option-p token "n" "name")
               (pop tokens)
               (when (%text-token (first tokens)) (setf name (pop tokens)))
               (return))
              ((or (equal token "") (%command-option-p token "s" "select"))
               (pop tokens)
               (loop
                 (when (or (null tokens) (%note-input-end (first tokens))) (return))
                 (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
                   (when (eq rest :none) (return))
                   (setf tokens rest)
                   (when (and entity (eq :insert (entity-handle-kind entity)))
                     (when (or (null tokens) (%note-input-end (first tokens))) (return))
                     (when (or (equal (first tokens) "") (%yes-answer-p (first tokens)))
                       (pop tokens)
                       (setf name (%entity-group-value entity 2))
                       (return))
                     ;; No: another one
                     (pop tokens))))
               (return))
              (t (return)))))
    (when (and name (clautolisp.drawing:find-block drawing name))
      (let ((inserts '()))
        (clautolisp.drawing:do-entities (entity drawing)
          (when (and (eq :insert (entity-handle-kind entity)) (equalp name (%entity-group-value entity 2)))
            (push entity inserts)))
        (dolist (insert (nreverse inserts)) (%synchronize-insert host insert))))
    tokens))

;;; --- SCALETEXT and JUSTIFYTEXT, which only AutoCAD has ---------------------------------------------------

(defparameter *text-base-options*
  (append '(("LEFT" . (0 . 0)) ("CENTER" . (1 . 0)) ("MIDDLE" . (4 . 0)) ("RIGHT" . (2 . 0)))
          (remove-if (lambda (option) (member (car option) '("A" "F") :test #'string=)) *text-justifications*)))

(defun %text-option (token)
  "The justification that TOKEN means, (HORIZONTAL . VERTICAL)."
  (and (stringp token)
       (let ((entry (assoc (string-left-trim "_" (%international-word token)) *text-base-options* :test #'string-equal)))
         (when (and entry (%text-token token)) (cdr entry)))))

(defun %attachment-of-justification (justification)
  "The attachment point, group 71 of an MTEXT, for JUSTIFICATION. One on the baseline is a bottom one."
  (destructuring-bind (h . v) justification
    (if (eql h 4) 5 (+ 1 h (* 3 (case v (3 0) (2 1) (t 2)))))))

(defun %text-vertical-code (entity) (if (eq :text (entity-handle-kind entity)) 73 74))

(defun %text-number (entity code default)
  (let ((n (%entity-group-value entity code))) (if (realp n) (coerce n 'double-float) default)))

(defun %text-anchor (entity justification &optional (height (%text-number entity 40 1.0d0)))
  "The way from the point JUSTIFICATION of the text ENTITY to its group 10, when it is HEIGHT high."
  (if (equal justification '(0 . 0))
      (list 0.0d0 0.0d0 0.0d0)
      (%text-first-point "TEXT" (car justification) (cdr justification)
                         (or (%entity-group-value entity (if (eq :attdef (entity-handle-kind entity)) 2 1)) "")
                         height (%text-number entity 41 1.0d0) (%text-number entity 50 0.0d0)
                         (list 0.0d0 0.0d0 0.0d0))))

(defun %mtext-corner (entity attachment &optional (height (%text-number entity 40 1.0d0)))
  "The way from the point ATTACHMENT of the MTEXT ENTITY to its upper left corner, when it is HEIGHT high; NIL
when we do not know its size."
  (multiple-value-bind (width tall)
      (%mtext-extents (format nil "~{~A~}" (append (%entity-groups entity 3) (%entity-groups entity 1)))
                      height (%text-number entity 41 0.0d0))
    (when width
      (multiple-value-bind (row column) (floor (1- attachment) 3)
        (let* ((x (- (* width (/ column 2)))) (y (* tall (/ row 2)))
               (axis (%entity-group-value entity 11))
               (angle (if (and (consp axis) (not (and (zerop (first axis)) (zerop (second axis)))))
                          (atan (second axis) (first axis))
                          (%text-number entity 50 0.0d0)))
               (c (cos angle)) (s (sin angle)))
          (list (- (* x c) (* y s)) (+ (* x s) (* y c)) 0.0d0))))))

(defun %texts-selected (entities)
  (remove-if-not (lambda (entity) (member (entity-handle-kind entity) '(:text :attdef :mtext))) entities))

(defun %scale-text (entity base height)
  "Give the text ENTITY the HEIGHT; the point BASE stays, NIL for its own one."
  (let ((mtext-p (eq :mtext (entity-handle-kind entity))) (point (%entity-group-value entity 10))
        (own (cons (or (%entity-group-value entity 72) 0) (or (%entity-group-value entity (%text-vertical-code entity)) 0))))
    (if mtext-p
        (let* ((attachment (or (%entity-group-value entity 71) 1))
               (wanted (if base (%attachment-of-justification base) attachment))
               (before (%mtext-corner entity wanted)) (after (%mtext-corner entity wanted height))
               (own-before (%mtext-corner entity attachment)) (own-after (%mtext-corner entity attachment height)))
          (when before
            ;; the corner, the wanted point, the new corner, its own point
            (%entity-set-group entity 10 (%v- (%v+ (%v- (%v+ point own-before) before) after) own-after))))
        (let* ((wanted (or base own))
               (way (%v- (%text-anchor entity wanted height) (%text-anchor entity wanted))))
          (%entity-set-group entity 10 (%v+ point way))
          (unless (equal own '(0 . 0))
            (let ((place (%v+ (%v- (%entity-group-value entity 10) (%text-anchor entity own height)) (list 0.0d0 0.0d0 0.0d0))))
              (unless (member (car own) '(3 5)) (%entity-set-group entity 11 place))))))
    (%entity-set-group entity 40 height)
    (%note-entity-modified entity)))

(defun %cmd-scaletext (host tokens)
  "SCALETEXT: a selection; the base point, Existing or one of JUSTIFYTEXT's; a height, Scale and a factor,
Paper and a height, or Match and a text."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((texts (%texts-selected entities)) (base nil) (height nil) (factor nil))
      (when texts
        (cond ((or (null tokens) (%note-input-end (first tokens))) (return-from %cmd-scaletext tokens))
              ((or (equal (first tokens) "") (%command-option-p (first tokens) "e" "existing")) (pop tokens))
              (t (setf base (%text-option (pop tokens)))))
        (cond ((%command-option-p (first tokens) "s" "scale")
               (pop tokens)
               (setf factor (%command-token-number (first tokens)))
               (when factor (pop tokens)))
              ((%command-option-p (first tokens) "m" "match")
               (pop tokens)
               (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
                 (unless (eq rest :none) (setf tokens rest))
                 (when (%texts-selected (list entity)) (setf height (%text-number entity 40 1.0d0)))))
              (t (when (%command-option-p (first tokens) "p" "paper") (pop tokens))
                 (setf height (%command-token-number (first tokens)))
                 (when height (pop tokens))))
        (dolist (entity texts)
          (let ((new (if factor (* factor (%text-number entity 40 1.0d0)) height)))
            (when (and new (plusp new)) (%scale-text entity base new))))))
    tokens))

(defun %justify-text (entity justification)
  "Give the text ENTITY the JUSTIFICATION; it stays where it is."
  (if (eq :mtext (entity-handle-kind entity))
      (let* ((attachment (%attachment-of-justification justification))
             (before (%mtext-corner entity (or (%entity-group-value entity 71) 1)))
             (after (%mtext-corner entity attachment)))
        (when before
          (%entity-set-group entity 10 (%v- (%v+ (%entity-group-value entity 10) before) after))
          (%entity-set-group entity 71 attachment)))
      (progn
        (%entity-set-group entity 72 (car justification))
        (%entity-set-group entity (%text-vertical-code entity) (cdr justification))
        (%entity-set-group entity 11 (if (equal justification '(0 . 0))
                                         (list 0.0d0 0.0d0 0.0d0)
                                         (%v- (%entity-group-value entity 10) (%text-anchor entity justification))))))
  (%note-entity-modified entity))

(defun %cmd-justifytext (host tokens)
  "JUSTIFYTEXT: a selection and the justification."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((texts (%texts-selected entities)))
      (when (and texts tokens (not (%note-input-end (first tokens))))
        (let ((justification (%text-option (pop tokens))))
          (when justification
            (dolist (entity texts) (%justify-text entity justification))))))
    tokens))

;;; --- The settings --------------------------------------------------------------------------------------

(defun %denominator-precision (denominator)
  "LUPREC for the fractions of an inch down to 1/DENOMINATOR; NIL for one there is not."
  (let ((n (and denominator (position (round denominator) '(1 2 4 8 16 32 64 128 256)))))
    (and n (= denominator (round denominator)) n)))

(defun %angle-answer (token)
  "The angle of TOKEN, in radians: degrees, or E, N, W, S."
  (let ((point (position-if (lambda (names) (apply #'%command-option-p token names))
                            '(("e" "east") ("n" "north") ("w" "west") ("s" "south")))))
    (cond (point (* point (/ pi 2)))
          ((%command-token-number token) (* (%command-token-number token) (/ pi 180))))))

(defun %cmd-units (host tokens)
  "-UNITS: the format of lengths and its precision, that of angles and its precision, the direction of the angle
0, and whether angles go clockwise. RETURN keeps each of them; one that is refused is asked again."
  (flet ((whole (low high)
           (lambda (token)
             (let ((n (%command-token-number token))) (and n (= n (round n)) (<= low n high) (round n))))))
    (with-answers (tokens)
      (flet ((ask (name reader &optional (function #'identity))
               (let ((value (answer reader)))
                 (when value (host-setvar host name (funcall function value))))))
        (ask "LUNITS" (whole 1 5))
        (ask "LUPREC" (if (member (%sysvar-value host "LUNITS" 2) '(4 5))
                          (lambda (token) (%denominator-precision (%command-token-number token)))
                          (whole 0 8)))
        (ask "AUNITS" (whole 1 5) #'1-)
        (ask "AUPREC" (whole 0 8))
        (ask "ANGBASE" #'%angle-answer)
        (ask "ANGDIR" (lambda (token)
                        (cond ((%yes-answer-p token) :clockwise)
                              ((%command-option-p token "n" "no") :counterclockwise)))
             (lambda (way) (if (eq way :clockwise) 1 0))))))
  tokens)

(defun %cmd-fill (host tokens) (%cmd-switch host tokens "FILLMODE" nil))
(defun %cmd-qtext (host tokens) (%cmd-switch host tokens "QTEXTMODE" nil))
(defun %cmd-regenauto (host tokens) (%cmd-switch host tokens "REGENMODE" nil))

(defun %cmd-ucsicon (host tokens)
  "UCSICON: ON, OFF, All and one of the others, Noorigin or ORigin."
  (with-answers (tokens)
    (let ((option (answer (lambda (token)
                            (cond ((%command-option-p token "on") :on)
                                  ((%command-option-p token "off") :off)
                                  ((%command-option-p token "or" "origin") :origin)
                                  ((%command-option-p token "n" "noorigin") :no-origin)
                                  ((%command-option-p token "a" "all") :all)))))
          (bits (let ((bits (%sysvar-value host "UCSICON" 3))) (if (integerp bits) bits 3))))
      (case option
        (:all (setf tokens (%cmd-ucsicon host tokens)))
        ((nil))
        (t (host-setvar host "UCSICON"
                        (ecase option
                          (:on (logior bits 1)) (:off (logandc2 bits 1))
                          (:origin (logior bits 2)) (:no-origin (logandc2 bits 2))))))))
  tokens)

(defun %cmd-delay (host tokens)
  "DELAY: the milliseconds, which have no effect here."
  (declare (ignore host))
  (with-answers (tokens) (answer #'%command-token-number))
  tokens)

(defun %cmd-audit (host tokens)
  "AUDIT: whether the errors are to be corrected; there are none."
  (declare (ignore host))
  (with-answers (tokens)
    (answer (lambda (token) (or (%yes-answer-p token) (%command-option-p token "n" "no")))))
  tokens)

(define-cador-command "SELECT" '%cmd-select)
(define-cador-command "QSELECT" '%cmd-qselect)
(define-cador-command "OOPS" '%cmd-oops)
(define-cador-command '("WBLOCK" "-WBLOCK") '%cmd-wblock)
(define-cador-command "ATTSYNC" '%cmd-attsync)
(define-cador-command "SCALETEXT" '%cmd-scaletext)
(define-cador-command "JUSTIFYTEXT" '%cmd-justifytext)
(define-cador-command '("UNITS" "-UNITS") '%cmd-units)
(define-cador-command "FILL" '%cmd-fill)
(define-cador-command "QTEXT" '%cmd-qtext)
(define-cador-command "REGENAUTO" '%cmd-regenauto)
(define-cador-command "UCSICON" '%cmd-ucsicon)
(define-cador-command "DELAY" '%cmd-delay)
(define-cador-command "AUDIT" '%cmd-audit)
