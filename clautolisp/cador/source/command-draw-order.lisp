;;;; command-draw-order.lisp -- DRAWORDER, and the SORTENTSTABLE that keeps the order.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-xref-command.lsp.
;;;;
;;;; The entry ACAD_SORTENTS of the extension dictionary of a block tells with which handle an entity (331) is
;;;; drawn (5), when that is not its own one. The entities are drawn in the order of these handles.

(in-package #:clautolisp.cador)

(defun %sort-table (host block-name)
  "The SORTENTSTABLE of the block BLOCK-NAME, or NIL."
  (let* ((owner (%extension-dictionary-owner-handle host (list :block-record block-name)))
         (dictionary (and owner (%extension-dictionary-handle host owner)))
         (handle (and dictionary (%live-handle-p host dictionary)
                      (cdr (assoc "ACAD_SORTENTS" (%dictionary-entries host dictionary) :test #'string-equal)))))
    (and handle (safe-find-entity (cador-active-drawing host) handle))))

(defun %ensure-extension-dictionary (host owner)
  "The handle of the extension dictionary of the table record OWNER, a handle; made if there is none."
  (let ((there (%extension-dictionary-handle host owner)))
    (if (and there (%live-handle-p host there))
        there
        (setf (gethash owner (%cador-extension-dictionaries host))
              (entity-handle-id
               (clautolisp.drawing:add-entity
                (cador-active-drawing host)
                (list (cons 0 "DICTIONARY") (cons 330 owner) (cons 100 "AcDbDictionary") (cons 280 1) (cons 281 1))
                :object-p t))))))

(defun %sort-pairs (table)
  "((HANDLE . SORT-HANDLE) ...) of the SORTENTSTABLE TABLE."
  (loop for ((code . value) next) on (rest (member '(100 . "AcDbSortentsTable") (entity-handle-data table) :test #'equal))
        when (and (eql code 331) (eql 5 (car next))) collect (cons value (cdr next))))

(defun %drawn-order (host block-name)
  "The entities of the block BLOCK-NAME, the first one drawn first."
  (let ((table (%sort-table host block-name)) (pairs (make-hash-table :test #'equalp)))
    (loop for (handle . place) in (and table (%sort-pairs table)) do (setf (gethash handle pairs) place))
    (flet ((place (entity)
             (let ((id (entity-handle-id entity)))
               (parse-integer (gethash id pairs id) :radix 16))))
      (stable-sort (mapcar (lambda (handle) (cador-find-entity-by-handle host handle))
                           (%block-entity-handles host block-name))
                   #'< :key #'place))))

(defun %set-drawn-order (host block-name entities)
  "Draw the ENTITIES of the block BLOCK-NAME, all of them, in their order."
  (let* ((handles (mapcar #'entity-handle-id entities))
         (sorted (sort (copy-list handles) #'< :key (lambda (handle) (parse-integer handle :radix 16))))
         ;; the entities by their handles
         (places (let ((places (make-hash-table :test #'equalp)))
                   (loop for handle in handles for place in sorted do (setf (gethash handle places) place))
                   places))
         (pairs (loop for handle in sorted
                      for place = (gethash handle places)
                      unless (equalp handle place) append (list (cons 331 handle) (cons 5 place))))
         (owner (%extension-dictionary-owner-handle host (list :block-record block-name)))
         (table (%sort-table host block-name)))
    (when owner
      (unless table
        (let ((dictionary (%ensure-extension-dictionary host owner)))
          (%add-dictionary-object host dictionary "ACAD_SORTENTS"
                                  (list (cons 0 "SORTENTSTABLE") (cons 330 dictionary) (cons 100 "AcDbSortentsTable")
                                        (cons 330 owner)))
          (setf table (%sort-table host block-name))))
      (let ((data (entity-handle-data table)))
        (setf (entity-handle-data table)
              (append (ldiff data (rest (member '(100 . "AcDbSortentsTable") data :test #'equal)))
                      (list (cons 330 owner)) pairs)))
      (%note-entity-modified table))))

(defun %move-in-order (order entities where &optional reference)
  "ORDER with ENTITIES, as they follow each other in it, at WHERE: :FRONT, :BACK, or :ABOVE or :UNDER those of
REFERENCE."
  (let* ((moved (remove-if-not (lambda (entity) (member entity entities)) order))
         (left (set-difference order moved))
         (left (remove-if-not (lambda (entity) (member entity left)) order))
         (place (ecase where
                  (:front (length left))
                  (:back 0)
                  (:above (let ((last (position-if (lambda (entity) (member entity reference)) left :from-end t)))
                            (and last (1+ last))))
                  (:under (position-if (lambda (entity) (member entity reference)) left)))))
    (if place
        (append (subseq left 0 place) moved (subseq left place))
        order)))

(defun %cmd-draworder (host tokens)
  "DRAWORDER: a selection; Above objects or Under objects, and these -- on BricsCAD one --, Front or Back, which
RETURN means."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (when (and entities tokens (not (%note-input-end (first tokens))))
      (let* ((token (pop tokens)) (reference '())
             (where (cond ((%command-option-p token "f" "front") :front)
                          ((or (equal token "") (%command-option-p token "b" "back")) :back)
                          ((%command-option-p token "a" "above") :above)
                          ((%command-option-p token "u" "under") :under))))
        (when (member where '(:above :under))
          (%report-edit-option "the reference of DRAWORDER" "a selection, until RETURN" "one entity")
          (if (%command-bricscad-p)
              (multiple-value-bind (entity rest) (%take-picked-entity host tokens)
                (unless (eq rest :none) (setf tokens rest reference (and entity (list entity)))))
              (let ((previous (cador-previous-selection host)))
                (multiple-value-setq (reference tokens) (%command-selection host tokens))
                (setf (cador-previous-selection host) previous))))
        (when where
          (let ((name (if (%in-model-space-p host) "*Model_Space" "*Paper_Space")))
            (%set-drawn-order host name
                              (%move-in-order (%drawn-order host name) entities where reference))))))
    tokens))

(define-cador-command "DRAWORDER" '%cmd-draworder)

;;; --- TEXTTOFRONT and HATCHTOBACK -----------------------------------------------------------------------

(defun %order-kinds (host kinds where)
  "Move the entities of KINDS in the current space to WHERE."
  (let* ((name (if (%in-model-space-p host) "*Model_Space" "*Paper_Space"))
         (order (%drawn-order host name))
         (entities (remove-if-not (lambda (entity) (member (entity-handle-kind entity) kinds)) order)))
    (when entities (%set-drawn-order host name (%move-in-order order entities where)))))

(defun %cmd-texttofront (host tokens)
  "TEXTTOFRONT: Text, Dimensions, or all of them, which RETURN means; AutoCAD has Leaders too."
  (let ((option (and tokens (not (%note-input-end (first tokens))) (pop tokens)))
        (texts '(:text :mtext)) (dimensions '(:dimension :arc_dimension :large_radial_dimension))
        (leaders '(:leader :multileader)))
    (flet ((is (&rest names) (apply #'%command-option-p option names)))
      (let ((kinds (cond ((null option) '())
                         ((is "t" "text") texts)
                         ((is "d" "dimensions") dimensions)
                         ((and (is "l" "leaders") (not (%command-bricscad-p))) leaders)
                         ((or (equal option "") (is "a" "all")) (append texts dimensions leaders)))))
        (when kinds (%order-kinds host kinds :front)))))
  tokens)

(defun %cmd-hatchtoback (host tokens)
  "HATCHTOBACK: all the hatches."
  (%order-kinds host '(:hatch) :back)
  tokens)

(define-cador-command "TEXTTOFRONT" '%cmd-texttofront)
(define-cador-command "HATCHTOBACK" '%cmd-hatchtoback)
