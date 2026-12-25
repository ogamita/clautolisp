;;;; command-names-scales.lisp -- -SCALELISTEDIT, UNDEFINE, REDEFINE, -XBIND, ATTREDEF, DIMREGEN and UPDATEFIELD.
;;;;
;;;; Measured on BricsCAD V25, V26 and V27 and AutoCAD 2022, 2026-12-25: probes/sunset/probe-more-commands-17.lsp, -18.lsp
;;;; and -19.lsp; UNDEFINE and REDEFINE on V26 only.

(in-package #:clautolisp.cador)

;;; --- -SCALELISTEDIT ---------------------------------------------------------------------------------------------------

(defparameter *default-scales*
  '((1 1) (1 2) (1 4) (1 5) (1 8) (1 10) (1 16) (1 20) (1 30) (1 40) (1 50) (1 100) (2 1) (4 1) (8 1) (10 1) (100 1))
  "The scales after Reset, (PAPER DRAWING): those of a new drawing of AutoCAD 2022, metric or not.")

(defun %scale-ratio (token)
  "(PAPER DRAWING) of 1:20, or of 1=20 on BricsCAD, both positive; or NIL."
  (let ((at (and (stringp token) (position-if (lambda (char) (find char ":=")) token))))
    (when (and at (char= #\= (char token at)))
      (%report-edit-option "a scale with an equals sign, for -SCALELISTEDIT" "refused" "taken")
      (unless (%command-bricscad-p) (setf at nil)))
    (when at
      (flet ((number (string)
               (let ((value (%command-token-number (string-trim " " string)))) (and (realp value) (plusp value) value))))
        (let ((paper (number (subseq token 0 at))) (drawing (number (subseq token (1+ at)))))
          (and paper drawing (list paper drawing)))))))

(defun %next-scale-key (keys)
  "The key after the last of KEYS, which are A0 to A9, B0 and so on in a new drawing."
  (let ((numbers (loop for key in keys
                       when (and (= 2 (length key)) (char<= #\A (char key 0) #\Z) (digit-char-p (char key 1)))
                         collect (+ (* 10 (- (char-code (char key 0)) 65)) (digit-char-p (char key 1))))))
    (multiple-value-bind (letter digit) (floor (if numbers (1+ (reduce #'max numbers)) 0) 10)
      (if (< letter 26)
          (format nil "~C~D" (code-char (+ 65 letter)) digit)
          (loop for number from 1 for key = (format nil "*A~D" number)
                unless (member key keys :test #'string-equal) return key)))))

(defun %reset-scales (host)
  "Leave the scales of a new drawing, and the current one, with the keys A0, A1 and so on. AutoCAD puts the current one
first."
  (let ((names (loop for (paper drawing) in *default-scales* collect (format nil "~D:~D" paper drawing))))
    (loop for (name) in (%annotation-scales host)
          unless (member name names :test #'string-equal)
            do (clautolisp.autolisp-host:host-remove-annotation-scale host name))
    (loop for name in names
          for (paper drawing) in *default-scales*
          do (%add-annotation-scale host name paper drawing #'%next-scale-key))
    (let ((dictionary (%named-object-handle host "ACAD_SCALELIST")))
      (when dictionary
        (flet ((give-keys (prefix)
                 (let* ((scales (%annotation-scales host)) (keys '())
                        (first (and (not (%command-bricscad-p))
                                    (find (%com-string (%sysvar-value host "CANNOSCALE" "1:1")) names :test #'equalp)))
                        (names (if first (cons first (remove first names :test #'equal)) names)))
                   (dolist (name (append names (set-difference (mapcar #'car scales) names :test #'string-equal)))
                     (let* ((handle (cdr (assoc name scales :test #'string-equal)))
                            (old (car (rassoc handle (%dictionary-entries host dictionary) :test #'equalp)))
                            (key (%next-scale-key keys)))
                       (push key keys)
                       (when old
                         (%rename-dictionary-entry host dictionary old (concatenate 'string prefix key))))))))
          ;; by way of keys that no scale has
          (give-keys "RESET-")
          (give-keys ""))))))

(defun %cmd-scalelistedit (host tokens)
  "-SCALELISTEDIT: Add (RETURN) with a name and a ratio, Delete with a name, Reset and Yes, ?, until Exit."
  (with-answers (tokens)
    (flet ((add ()
            (let ((name (answer (lambda (token)
                                  (let ((name (%answer-text token)))
                                    (and name (not (assoc name (%annotation-scales host) :test #'string-equal)) name))))))
              (when name
                (let ((ratio (answer #'%scale-ratio)))
                  (when ratio
                    (%add-annotation-scale host name (first ratio) (second ratio) #'%next-scale-key)))))))
    (loop
      (case (answer (lambda (token)
                      (cond ((%command-option-p token "a" "add") :add)
                            ((%command-option-p token "d" "delete") :delete)
                            ((%command-option-p token "r" "reset") :reset)
                            ((%command-option-p token "e" "exit") :exit)
                            ((string= token "?") :list))))
        (:add (add))
        (:delete
         ;; one name, no list; 1:1 and the current one stay
         (let ((name (answer #'%answer-text)))
           (when name (clautolisp.autolisp-host:host-remove-annotation-scale host name))))
        (:reset
         (when (eq :yes (answer (lambda (token) (cond ((%command-option-p token "y" "yes") :yes)
                                                      ((or (string= token "") (%command-option-p token "n" "no")) :no)))))
           (%reset-scales host)))
        (:exit (return))
        (:list)
        ;; RETURN: Add
        (t (unless (%input-ended-early-p) (add))))
      (when (or (null tokens) (%input-ended-early-p)) (return)))))
  tokens)

(define-cador-command "-SCALELISTEDIT" '%cmd-scalelistedit)

;;; --- UNDEFINE and REDEFINE ---------------------------------------------------------------------------------------------

(defun %undefined-command-p (host token name)
  "Whether UNDEFINE took the command NAME away; a dot in TOKEN, before the name, runs it all the same."
  (and (member name (cador-undefined-commands host) :test #'equal)
       (not (find #\. token :end (position-if-not (lambda (char) (find char "._")) token)))))

(defun %named-command (host token)
  "The name of the command of the engine that TOKEN is, or NIL; a bare international name is none in another language."
  (let ((name (and (stringp token) (not (%bare-international-name host token))
                   (%resolve-command-name host (%command-name token)))))
    (and name (gethash name *cador-commands*) name)))

(defun %cmd-undefine (host tokens)
  (with-answers (tokens)
    (let ((name (%named-command host (answer #'%answer-text))))
      (when name (pushnew name (cador-undefined-commands host) :test #'equal))))
  tokens)

(defun %cmd-redefine (host tokens)
  (with-answers (tokens)
    (let ((name (%named-command host (answer #'%answer-text))))
      (when name
        (setf (cador-undefined-commands host) (remove name (cador-undefined-commands host) :test #'equal)))))
  tokens)

(define-cador-command "UNDEFINE" '%cmd-undefine)
(define-cador-command "REDEFINE" '%cmd-redefine)

;;; --- -XBIND ------------------------------------------------------------------------------------------------------------

(defun %names-in-block (host name)
  "((TABLE . NAME) ...) of what the entities of the block NAME use of a reference."
  (let ((found '()))
    (flet ((note (table name)
             (when (and (stringp name) (find #\| name)) (pushnew (cons table name) found :test #'equalp))))
      (dolist (handle (%block-entity-handles host name) found)
        (let ((entity (cador-find-entity-by-handle host handle)))
          (when entity
            (note :layer (%com-string (%entity-group-value entity 8)))
            (note :ltype (%com-string (%entity-group-value entity 6)))
            (case (entity-handle-kind entity)
              ((:text :mtext :attdef :attrib) (note :style (%com-string (%entity-group-value entity 7))))
              (:insert (note :block-record (%com-string (%entity-group-value entity 2))))
              ((:dimension :leader) (note :dimstyle (%com-string (%entity-group-value entity 3)))))))))))

(defun %bind-names (host kind name)
  "Make the record NAME, REFERENCE|RECORD, of the table KIND one of the drawing, with what a block uses.
SPEC-UNCERTAIN: that a block takes its layers, linetypes and styles along is from the documentation of AutoCAD."
  (let ((drawing (cador-active-drawing host)) (mapping (make-hash-table :test #'equal)))
    (labels ((note (kind name)
               (unless (gethash (cons kind (string-upcase name)) mapping)
                 (let ((bar (position #\| name)) (names (%table-names drawing kind)))
                   (setf (gethash (cons kind (string-upcase name)) mapping)
                         (loop for n from 0
                               for new = (format nil "~A$~D$~A" (subseq name 0 bar) n (subseq name (1+ bar)))
                               unless (member new names :test #'string-equal) return new)))
                 (when (eq kind :block-record)
                   (loop for (table . used) in (%names-in-block host name) do (note table used))))))
      (note kind name))
    ;; as when the whole reference is bound: the flags first
    (loop for (kind . upcased) being the hash-keys of mapping
          for old = (find upcased (%table-names drawing kind) :test #'string-equal)
          do (if (eq kind :block-record)
                 (%put-block-header-group host old 70 (logandc2 (%block-flags host old) 48))
                 (%set-table-record-group host kind old 70 (logandc2 (%layer-like-flags host kind old) 48))))
    (%rename-records drawing mapping)
    (clautolisp.drawing:note-drawing-modified drawing)))

(defun %cmd-xbind (host tokens)
  "-XBIND: Block, Dimstyle, LAyer, LType or Style, and names with the one of their reference. A pattern takes those that it
matches on AutoCAD, none on BricsCAD."
  (with-answers (tokens)
    (let* ((kind (answer (lambda (token)
                           (cond ((%command-option-p token "b" "block") :block-record)
                                 ((%command-option-p token "d" "dimstyle") :dimstyle)
                                 ((%command-option-p token "la" "layer") :layer)
                                 ((%command-option-p token "lt" "ltype") :ltype)
                                 ((%command-option-p token "s" "style") :style)))))
           (names (and kind (answer #'%answer-text))))
      (when names
        (dolist (name (%split-string-on #\, names))
          (let ((pattern (and (find-if (lambda (char) (find char "*?")) name)
                              (progn (%report-edit-option "a pattern of names, for -XBIND" "all that it matches" "none")
                                     (not (%command-bricscad-p)))))
                (known (remove-if-not (lambda (known) (find #\| known)) (%table-names (cador-active-drawing host) kind))))
            (dolist (old (if pattern
                             (remove-if-not (lambda (known) (simple-wildcard-match-p known name)) known)
                             (remove name known :test-not #'string-equal)))
              ;; one that a block took along is bound already
              (when (find old (%table-names (cador-active-drawing host) kind) :test #'string-equal)
                (%bind-names host kind old))))))))
  tokens)

(define-cador-command "-XBIND" '%cmd-xbind)

;;; --- ATTREDEF ----------------------------------------------------------------------------------------------------------

(defun %cmd-attredef (host tokens)
  "ATTREDEF: a block that is there, what makes it now, with attribute definitions, and its base point; its inserts get the
new attributes, and keep the values of those with the same tag."
  (with-answers (tokens)
    (let ((name (answer (lambda (token)
                          (let ((record (and (%text-token token) (cador-find-table-record host :block-record token))))
                            (and record (symbol-table-record-name record)))))))
      (when name
        (multiple-value-bind (entities rest) (%command-selection host tokens)
          (setf tokens rest)
          ;; it ends without any definition
          (when (find :attdef entities :key #'entity-handle-kind)
            (let ((base (answer #'%command-token-point)))
              (when base
                (%define-block-of host name base entities :definitions-last t)
                (let ((inserts '()))
                  (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
                    (when (and (eq :insert (entity-handle-kind entity))
                               (equalp name (%com-string (%entity-group-value entity 2))))
                      (push entity inserts)))
                  ;; new inserts take the place of the old ones
                  (dolist (insert (nreverse inserts))
                    (let ((new (%clone-entity-with-run host insert :signal t)))
                      (%note-erased-entities host (list insert))
                      (%erase-entity-and-run host insert)
                      (%synchronize-insert host new)))))))))))
  tokens)

(define-cador-command "ATTREDEF" '%cmd-attredef)

;;; --- DIMREGEN and UPDATEFIELD ------------------------------------------------------------------------------------------

(defun %redraw-dimensions (host &optional style)
  "Draw the dimensions of STYLE, or all, again."
  (let ((entities '()))
    (clautolisp.drawing:do-entities (entity (cador-active-drawing host))
      (when (and (%dimension-p entity)
                 (or (null style)
                     (equalp style (or (%com-string (%entity-group-value entity 3)) "Standard"))))
        (push entity entities)))
    (dolist (entity (nreverse entities))
      (setf (entity-handle-data entity) (%drawn-again host (entity-handle-data entity))))))

(defun %cmd-dimregen (host tokens)
  (%redraw-dimensions host)
  tokens)

(defun %cmd-updatefield (host tokens)
  "UPDATEFIELD: takes its selection. The fields are what they were: nothing here computes them."
  (nth-value 1 (%command-selection host tokens)))

(define-cador-command "DIMREGEN" '%cmd-dimregen)
(define-cador-command "UPDATEFIELD" '%cmd-updatefield)
