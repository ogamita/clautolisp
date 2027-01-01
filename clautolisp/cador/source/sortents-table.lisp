;;;; sortents-table.lisp -- the methods of the SortentsTable, the object that keeps the draw order of a block.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-sortents-table.lsp.

(in-package #:clautolisp.cador)

(defun %sort-table-block (host object)
  "The name of the block whose order the SortentsTable OBJECT keeps."
  (let* ((table (%resolve-backing-entity host object))
         (owner (cdr (assoc 330 (rest (member '(100 . "AcDbSortentsTable") (entity-handle-data table) :test #'equal))))))
    (or (and owner (%block-name-of-record host owner))
        (%automation-error "Automation Error. The table belongs to no block."))))

(defun %block-name-of-record (host handle)
  "The name of the block whose BLOCK_RECORD has the HANDLE, or NIL."
  (find-if (lambda (name) (equalp handle (%extension-dictionary-owner-handle host (list :block-record name))))
           (%record-names host :block-record)))

(defun %sort-table-dxf (host dictionary)
  "The groups of a new SORTENTSTABLE in DICTIONARY, the handle of the extension dictionary of a block."
  (let ((owner (cdr (assoc 330 (entity-handle-data (safe-find-entity (cador-active-drawing host) dictionary))))))
    (list (cons 0 "SORTENTSTABLE") (cons 330 dictionary) (cons 100 "AcDbSortentsTable") (cons 330 (or owner "0")))))

(defun %objects-in-block (host name objects)
  "The entities of OBJECTS, an array or a list of VLA-objects, all of them in the block NAME."
  (let ((order (%drawn-order host name)))
    (loop for vla in (%com-list objects)
          for handle = (%vla-handle host vla)
          collect (or (and handle (find handle order :key #'entity-handle-id :test #'equalp))
                      (%automation-error "Automation Error. The object is not in the block of the table.")))))

(defun %sort-table-move (where)
  "The method that moves the objects of its first argument to WHERE; the second one is the reference."
  (lambda (host object args)
    (when (null (first args)) (%automation-error "Automation Error. An array of objects was expected, got nil."))
    (let* ((name (%sort-table-block host object))
           (moved (%objects-in-block host name (first args)))
           (reference (and (member where '(:above :under)) (%objects-in-block host name (list (second args))))))
      (%set-drawn-order host name (%move-in-order (%drawn-order host name) moved where reference))
      nil)))

(defun %sort-table-swap (host object args)
  "SwapOrder(Object1, Object2). An object with itself ends BricsCAD."
  (let* ((name (%sort-table-block host object))
         (one (first (%objects-in-block host name (list (first args)))))
         (two (first (%objects-in-block host name (list (second args))))))
    (when (eq one two)
      (clautolisp.autolisp-runtime:report-vendor-crash "SwapOrder" "an object with itself" :bricscad "BricsCAD ends"))
    (%set-drawn-order host name (mapcar (lambda (entity) (cond ((eq entity one) two) ((eq entity two) one) (t entity)))
                                        (%drawn-order host name)))
    nil))

(defun %sort-table-set-relative (host object args)
  "SetRelativeDrawOrder(Objects): the objects take their own places in the order they are given."
  (let* ((name (%sort-table-block host object))
         (given (%objects-in-block host name (first args)))
         (left given))
    (%set-drawn-order host name (mapcar (lambda (entity) (if (member entity given) (pop left) entity))
                                        (%drawn-order host name)))
    nil))

(defun %order-as-objects (host entities)
  (%com-array :object (mapcar (lambda (entity) (%handle->vla host (entity-handle-id entity))) entities)))

(defun %order-in-force (host name honor)
  "The entities of the block NAME, the first one drawn first. When SORTENTS counts, but on BricsCAD, and is 0, nothing is
sorted: they are as they were made."
  (let ((order (%drawn-order host name)))
    (if (and (%com-true-p honor) (not (%bricscad-p)) (eql 0 (host-getvar host "SORTENTS")))
        (let ((made (%block-entity-handles host name)))
          (sort (copy-list order) #'< :key (lambda (entity) (position (entity-handle-id entity) made :test #'equalp))))
        order)))

(defun %sort-table-full-order (host object args)
  "GetFullDrawOrder(Objects, HonorSortents): all the objects of the block, the first one drawn first."
  (list (%order-as-objects host (%order-in-force host (%sort-table-block host object) (car (last args))))))

(defun %sort-table-relative-order (host object args)
  "GetRelativeDrawOrder(Objects, HonorSortents): the objects given, in the order they are drawn. The quoted variable with the
array that has this method give its result here is refused by both products."
  (when (member (%current-product) '(:autocad :bricscad))
    (%automation-error "Automation Error. Invalid object array."))
  (let* ((name (%sort-table-block host object))
         (given (%objects-in-block host name (first args))))
    (list (%order-as-objects host (remove-if-not (lambda (entity) (member entity given))
                                                  (%order-in-force host name (second args)))))))

(defun %sort-table-block-method (host object args)
  "Block(): the block whose order it is."
  (declare (ignore args))
  (host-vlax-invoke-method host (host-vlax-get-property
                                 host (host-vlax-get-property host (host-vlax-get-acad-object host) "ActiveDocument") "Blocks") "Item"
                           (list (%al-string (%sort-table-block host object)))))

(push (list :sortentstable
            (cons "MoveToTop" (%sort-table-move :front))
            (cons "MoveToBottom" (%sort-table-move :back))
            (cons "MoveAbove" (%sort-table-move :above))
            (cons "MoveBelow" (%sort-table-move :under))
            (cons "SwapOrder" '%sort-table-swap)
            (cons "SetRelativeDrawOrder" '%sort-table-set-relative)
            (cons "GetFullDrawOrder" '%sort-table-full-order)
            (cons "GetRelativeDrawOrder" '%sort-table-relative-order)
            (cons "Block" '%sort-table-block-method)
            (cons "Delete" '%delete-dictionary-object-method))
      *collection-methods*)
