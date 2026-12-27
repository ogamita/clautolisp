(in-package #:clautolisp.cador)

;;;; GROUP, -GROUP and UNGROUP, and the groups in the selections and in the copies.
;;;;
;;;; Built against probes/sunset/probe-group-commands.lsp and -2.lsp. A group is an object GROUP
;;;; of the dictionary ACAD_GROUP: 300 its description, 70 1 without a name (the key is then "*A1",
;;;; "*A2" ...), 71 1 when it is selectable, a 340 for each entity. With PICKSTYLE 1 or 3, what
;;;; selects an entity selects the selectable groups it is in, whole. BricsCAD V25 and V27 do the same;
;;;; AutoCAD 2022 has the differences that %REPORT-GROUP-DIVERGENCE reports.

(defun %report-group-divergence (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "group-command" "COMMAND" given autocad bricscad))

(defun %groups (host)
  "The (NAME . HANDLE) of the groups of the drawing, by name."
  (let ((dictionary (%named-object-handle host "ACAD_GROUP")))
    (and dictionary (%live-handle-p host dictionary) (%dictionary-entries host dictionary))))

(defun %group-object (host handle)
  (safe-find-entity (cador-active-drawing host) handle))

(defun %group-selectable-p (host handle)
  (not (eql 0 (%entity-group-value (%group-object host handle) 71))))

(defun %group-entities (host handle)
  (mapcar (lambda (member) (safe-find-entity (cador-active-drawing host) member))
          (%group-handles host handle)))

(defun %with-groups (host entities)
  "ENTITIES, each with the others of its selectable groups, in their order, when PICKSTYLE says so."
  (let ((groups (and (logtest 1 (let ((style (%sysvar-value host "PICKSTYLE" 1)))
                                  (if (integerp style) style 1)))
                     (loop for (nil . handle) in (%groups host)
                           when (%group-selectable-p host handle)
                             collect (%group-entities host handle)))))
    (if (null groups)
        entities
        (let ((result '()))
          (dolist (entity entities (nreverse result))
            (dolist (group groups)
              (when (member entity group)
                (dolist (other group) (pushnew other result))))
            (pushnew entity result))))))

(defun %take-group-selection (host tokens)
  "(values ENTITIES REST): the names after the option Group, up to that of a selectable group, or
RETURN."
  (loop
    (let ((token (pop tokens)))
      (when (or (null token) (equal token "")) (return (values '() tokens)))
      (let ((group (and (stringp token) (assoc token (%groups host) :test #'string-equal))))
        (when (and group (%group-selectable-p host (cdr group)))
          (return (values (%group-entities host (cdr group)) tokens)))))))

;;; --- Making and changing them ----------------------------------------------------------

(defun %next-unnamed-group (host)
  "The next \"*A<n>\": the numbers of the groups that are gone are not used again."
  (let* ((drawing (cador-active-drawing host))
         (made (loop for handle in (clautolisp.drawing:drawing-creation-order drawing)
                     for entity = (clautolisp.drawing:find-entity drawing handle)
                     count (and entity (eq :group (entity-handle-kind entity))
                                (eql 1 (%entity-group-value entity 70)))))
         (used (loop for (name . nil) in (%groups host)
                     maximize (or (and (< 2 (length name)) (string-equal "*A" name :end2 2)
                                       (parse-integer name :start 2 :junk-allowed t))
                                  0))))
    (format nil "*A~D" (1+ (max made (or used 0))))))

(defun %make-group (host name description entities)
  "A group of ENTITIES; without a name when NAME is NIL."
  (%document-collection-property host "Groups") ; makes ACAD_GROUP
  (let ((key (or name (%next-unnamed-group host)))
        (dictionary (%named-object-handle host "ACAD_GROUP")))
    (%add-dictionary-object host dictionary key
                            (substitute-if (cons 300 description) (lambda (pair) (eql 300 (car pair)))
                                           (substitute-if (cons 70 (if name 0 1))
                                                          (lambda (pair) (eql 70 (car pair)))
                                                          (%group-dxf))))
    (%set-group-handles host (cdr (assoc key (%groups host) :test #'string-equal))
                        (mapcar #'entity-handle-id entities))))

(defun %copy-rounds (copies)
  "COPIES, the (ENTITY . COPY) in their order, in lists: an entity copied again starts another one."
  (let ((rounds '()))
    (dolist (copy copies (nreverse rounds))
      (if (or (null rounds) (assoc (car copy) (first rounds)))
          (push (list copy) rounds)
          (push copy (first rounds))))))

(defun %copy-groups (host copies)
  "Make groups of COPIES, the (ENTITY . COPY) in their order: each time all the entities of a
selectable group were copied, their copies are in a new group without a name."
  (let ((groups (loop for (nil . handle) in (%groups host)
                      for entities = (%group-entities host handle)
                      when (and entities (%group-selectable-p host handle))
                        collect (cons handle entities))))
    (when groups
      (dolist (round (%copy-rounds copies))
        (loop for (handle . entities) in groups
              for new = (mapcar (lambda (entity) (cdr (assoc entity round))) entities)
              for text = (or (%entity-group-value (%group-object host handle) 300) "")
              when (every #'identity new)
                do (unless (equal text "")
                     (%report-group-divergence "a copy of a group with a description"
                                               "the new group has none" "it has the same"))
                   (%make-group host nil (if (%command-bricscad-p) text "") new))))))

;;; --- The commands --------------------------------------------------------------------------

(defun %refused-group-name-p (name)
  (or (%refused-record-name-p name)
      (find #\* name)
      (and (find #\Space name)
           (progn (%report-group-divergence "a name of group with a space" "it is refused" "it is accepted")
                  (not (%command-bricscad-p))))))

(defun %take-group (host tokens)
  "(values HANDLE REST NAME) of the group TOKENS name; NIL for the handle ends the command. AutoCAD asks
for another name after one that is unknown, until RETURN."
  (unless (%command-bricscad-p)
    (loop while (and (rest tokens) (stringp (first tokens)) (string/= "" (first tokens))
                     (not (assoc (first tokens) (%groups host) :test #'string-equal)))
          do (pop tokens)))
  (let ((entry (and (%text-token (first tokens))
                    (assoc (first tokens) (%groups host) :test #'string-equal))))
    (values (cdr entry) (rest tokens) (car entry))))

(defun %take-new-group (host name tokens)
  "Read the description and the entities of the group NAME, make it, and give the tokens after them."
  (let ((description (or (%text-token (first tokens)) "")))
    (multiple-value-bind (entities rest) (%command-selection host (rest tokens))
      (when entities
        (let ((old (cdr (assoc name (%groups host) :test #'string-equal))))
          (when old (%erase-dictionary-object host old)))
        (%make-group host (if (equal name "*") nil (string-upcase name)) description entities))
      rest)))

(defun %group-create (host tokens)
  (loop
    (let ((name (pop tokens)))
      (cond ((or (not (%text-token name)) (equal name "")) (return tokens))
            ;; the list of the groups with a pattern, then the name
            ((equal name "?") (funcall '%list-groups host (%text-token (pop tokens))))
            ;; one that is there: AutoCAD asks whether to define it again, BricsCAD for another name
            ((assoc name (%groups host) :test #'string-equal)
             (unless (%command-bricscad-p)
               (loop until (or (null tokens) (%note-input-end (first tokens)) (equal "" (first tokens))
                               (%command-option-p (first tokens) "y" "yes" "n" "no"))
                     do (pop tokens))
               (cond ((or (null tokens) (%note-input-end (first tokens))) (return tokens))
                     ((%command-option-p (pop tokens) "y" "yes")
                      (return (%take-new-group host name tokens)))
                     (t (return tokens)))))
            ((and (not (equal name "*")) (%refused-group-name-p name))
             (if (%command-bricscad-p) (return tokens)))
            (t (return (%take-new-group host name tokens)))))))

(defun %group-reorder (host handle tokens)
  "Order: RETURN or Reverse reverses the group; otherwise the place of the first entity to
move, from 0, its new place, and how many."
  (let ((members (%group-handles host handle))
        (from (%command-token-number (first tokens))))
    (cond ((%note-input-end (first tokens)) tokens)
          ((or (%command-bricscad-p) (null from))
           (%set-group-handles host handle (reverse members))
           (if (%command-bricscad-p) (%consume-through-return tokens) (rest tokens)))
          (t (let* ((to (%command-token-number (second tokens)))
                    (count (or (%command-token-number (third tokens)) 1))
                    (from (round from))
                    (end (and to (+ from (round count)))))
               (when (and to (<= 0 from) (< from end) (<= end (length members)) (<= 0 to))
                 (let* ((moved (subseq members from end))
                        (left (append (subseq members 0 from) (subseq members end)))
                        (place (min (round to) (length left))))
                   (%set-group-handles host handle
                                       (append (subseq left 0 place) moved (subseq left place)))))
               (nthcdr 3 tokens))))))

(defun %cmd--group (host tokens)
  "-GROUP and GROUP: Order, Add, Remove, Explode, REName, Selectable or Create,
which RETURN means too, then the name of the group."
  (loop
    (let ((token (pop tokens)))
      (flet ((is (&rest spellings) (apply #'%command-option-p token spellings))
             (with-group (function)
               (multiple-value-bind (handle rest name) (%take-group host tokens)
                 (return (if handle (funcall function handle rest name) rest)))))
        (cond
          ((null token) (return nil))
          ((or (equal token "") (is "c" "create")) (return (%group-create host tokens)))
          ((is "?") (funcall '%list-groups host (%text-token (pop tokens))))
          ((is "a" "add")
           (with-group (lambda (handle rest name)
                         (declare (ignore name))
                         (multiple-value-bind (entities rest) (%command-selection host rest)
                           (let ((present (%group-handles host handle)))
                             (%set-group-handles
                              host handle
                              (append present
                                      (remove-if (lambda (member) (member member present :test #'equalp))
                                                 (mapcar #'entity-handle-id entities)))))
                           rest))))
          ((is "r" "remove")
           (with-group (lambda (handle rest name)
                         (declare (ignore name))
                         ;; the entities given alone, not their groups
                         (multiple-value-bind (entities rest) (%command-selection host rest :groups nil)
                           (let ((gone (mapcar #'entity-handle-id entities)))
                             (%set-group-handles
                              host handle
                              (remove-if (lambda (member) (member member gone :test #'equalp))
                                         (%group-handles host handle))))
                           rest))))
          ((is "e" "explode")
           (with-group (lambda (handle rest name)
                         (declare (ignore name))
                         (%erase-dictionary-object host handle)
                         rest)))
          ((is "ren" "rename")
           (with-group (lambda (handle rest name)
                         (declare (ignore handle))
                         (let ((new (first rest)))
                           (unless (or (not (%text-token new)) (equal new "") (%refused-group-name-p new)
                                       (assoc new (%groups host) :test #'string-equal))
                             (when (some #'lower-case-p new)
                               (%report-group-divergence "a new name in lower case for a group"
                                                         "it is in capitals" "it is as given"))
                             (%rename-dictionary-entry
                              host (%named-object-handle host "ACAD_GROUP") name
                              (if (%command-bricscad-p) new (string-upcase new)))))
                         (rest rest))))
          ((is "s" "selectable")
           ;; the question is whether to change it
           (with-group (lambda (handle rest name)
                         (declare (ignore name))
                         (when (%command-option-p (first rest) "y" "yes")
                           (%entity-set-group (%group-object host handle) 71
                                              (if (%group-selectable-p host handle) 0 1)))
                         (rest rest))))
          ((is "o" "order")
           (with-group (lambda (handle rest name)
                         (declare (ignore name))
                         (%group-reorder host handle rest)))))))))

(defun %cmd-ungroup (host tokens)
  "UNGROUP: an entity of the group, or Name and its name. AutoCAD explodes a group that is not selectable
too; for an entity of several groups it offers the last one, then with Next the one before."
  (if (%command-option-p (first tokens) "n" "name")
      (multiple-value-bind (handle rest) (%take-group host (rest tokens))
        (when handle (%erase-dictionary-object host handle))
        rest)
      (let* ((token (first tokens)) (bricscad (%command-bricscad-p))
             (named (and (stringp token) (not (%command-token-point token))
                         (safe-find-entity (cador-active-drawing host) token)))
             (entities (and token (not (equal token "")) (not (%note-input-end token))
                            (%command-selection host (list token) :groups nil)))
             (handles (and entities
                           (loop for (nil . group) in (%groups host)
                                 when (and (or (not bricscad) (%group-selectable-p host group))
                                           (member (first entities) (%group-entities host group)))
                                   collect group))))
        (when (and handles named)
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "group-command" "UNGROUP" "an entity name" "its group is exploded" "no group is found"))
        (cond ((or (null handles) (and named bricscad)) (%consume-through-return tokens))
              (bricscad
               (%erase-dictionary-object host (first handles))
               (if (equal (second tokens) "") (cddr tokens) (rest tokens)))
              (t
               (setf handles (sort handles #'> :key (lambda (handle) (parse-integer handle :radix 16))))
               (pop tokens)
               (when (rest handles)
                 (loop
                   (let ((token (first tokens)))
                     (cond ((or (null tokens) (%note-input-end token)) (return-from %cmd-ungroup tokens))
                           ((or (equal token "") (%command-option-p token "a" "accept"))
                            (pop tokens) (return))
                           ((%command-option-p token "n" "next")
                            (pop tokens)
                            (setf handles (append (rest handles) (list (first handles)))))
                           (t (pop tokens))))))
               (%erase-dictionary-object host (first handles))
               (if (equal (first tokens) "") (rest tokens) tokens))))))

(define-cador-command "-GROUP"  '%cmd--group)
(define-cador-command "GROUP"   '%cmd--group) ; so on both products, from a program
(define-cador-command "UNGROUP" '%cmd-ungroup)
