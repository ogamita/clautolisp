(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;; --- Construction & handle normalisation -------------------------

(test make-drawing-defaults
  (let ((d (make-drawing)))
    (is (drawing-p d))
    (is (string= "Drawing.dwg" (drawing-name d)))
    (is (null (drawing-path d)))
    (is (= 16 (drawing-handle-seed d)))
    (is (zerop (hash-table-count (drawing-entities d))))
    (is (null (drawing-creation-order d)))
    (is (dictionary-p (drawing-named-object-dictionary d)))))

(test handle-normalisation
  (is (= 255 (handle->integer 255)))
  (is (= 255 (handle->integer "FF")))
  (is (= 255 (handle->integer "ff")))          ; case-insensitive
  (is (= 255 (handle->integer "00FF")))         ; leading zeros
  (is (string= "FF" (handle->string 255)))
  (is (string= "FF" (handle->string "ff")))     ; canonicalised
  (is (string= "10" (handle->string 16)))
  (signals drawing-error (handle->integer "xyz")))

(test allocate-handle-returns-integer-and-bumps
  (let ((d (make-drawing)))
    (is (= 16 (allocate-handle d)))
    (is (= 17 (allocate-handle d)))
    (is (= 18 (drawing-handle-seed d)))))

;;; --- add-entity --------------------------------------------------

(test add-entity-allocates-and-stores-pure-form
  (let* ((d (make-drawing))
         (e (add-entity d '((0 . "LINE") (8 . "0") (10 1.0 2.0 0.0)))))
    (is (entity-handle-p e))
    (is (eq :line (entity-kind e)))
    (is (string= "10" (entity-handle-string e)))   ; seed 16 -> "10"
    (is (= 16 (entity-handle-integer e)))
    ;; (5 . "10") injected, no (-1 …) stored (pure form, REVIEW-1).
    (is (equal '(5 . "10") (assoc 5 (entity-dxf e))))
    (is (null (assoc -1 (entity-dxf e))))
    (is (equal '(8 . "0") (assoc 8 (entity-dxf e))))
    (is (= 1 (drawing-entity-count d)))
    (is (eq e (find-entity d 16)))
    (is (eq e (find-entity d "10")))))

(test add-entity-explicit-handle-keeps-seed-ahead
  (let* ((d (make-drawing))
         (e (add-entity d '((0 . "CIRCLE")) :handle 255)))
    (is (string= "FF" (entity-handle-string e)))
    (is (eq e (find-entity d "ff")))               ; case-insensitive lookup
    (is (= 256 (drawing-handle-seed d))))          ; seed bumped past 255
  )

(test add-entity-strips-caller-bookkeeping-codes
  (let* ((d (make-drawing))
         (e (add-entity d '((0 . "TEXT") (-1 . :bogus) (5 . "999") (1 . "hi")))))
    (is (null (assoc -1 (entity-dxf e))))
    (is (string= "10" (cdr (assoc 5 (entity-dxf e)))))   ; host-owned, not "999"
    (is (equal '(1 . "hi") (assoc 1 (entity-dxf e))))))

(test add-entity-requires-group-0-marker
  (let ((d (make-drawing)))
    (signals drawing-error (add-entity d '((8 . "0"))))))

;;; --- find / map / count ------------------------------------------

(test map-entities-walks-in-creation-order
  (let ((d (make-drawing)))
    (add-entity d '((0 . "A")))
    (add-entity d '((0 . "B")))
    (add-entity d '((0 . "C")))
    (let ((kinds '()))
      (map-entities (lambda (e) (push (entity-kind e) kinds)) d)
      (is (equal '(:a :b :c) (nreverse kinds))))
    (is (= 3 (drawing-entity-count d)))))

(test do-entities-supports-early-return
  (let ((d (make-drawing)))
    (add-entity d '((0 . "A")))
    (add-entity d '((0 . "B")))
    (is (eq :a (do-entities (e d) (return (entity-kind e)))))))

;;; --- modify-entity -----------------------------------------------

(test modify-entity-preserves-handle
  (let* ((d (make-drawing))
         (e (add-entity d '((0 . "LINE") (8 . "0")))))
    (is (eq e (modify-entity d 16 '((0 . "LINE") (8 . "WALLS") (5 . "999")))))
    (is (string= "10" (cdr (assoc 5 (entity-dxf e)))))   ; handle preserved
    (is (equal '(8 . "WALLS") (assoc 8 (entity-dxf e))))
    (is (null (modify-entity d 9999 '((0 . "LINE")))))))  ; absent -> nil

;;; --- deleted status: reader / setter / setf / togglef ------------

(test entity-deleted-status-reader-and-setter
  (let ((d (make-drawing)))
    (add-entity d '((0 . "LINE")))
    (is (null (entity-deleted-status d 16)))
    (is (eq t (set-entity-deleted-status d 16 t)))
    (is (eq t (entity-deleted-status d 16)))
    ;; find-entity hides deleted unless :include-deleted
    (is (null (find-entity d 16)))
    (is (entity-handle-p (find-entity d 16 :include-deleted t)))
    ;; setf place
    (setf (entity-deleted-status d 16) nil)
    (is (null (entity-deleted-status d 16)))
    ;; togglef
    (togglef (entity-deleted-status d 16))
    (is (eq t (entity-deleted-status d 16)))
    (togglef (entity-deleted-status d 16))
    (is (null (entity-deleted-status d 16)))))

(test deleted-status-signals-on-absent
  (let ((d (make-drawing)))
    (signals drawing-error (entity-deleted-status d 9999))
    (signals drawing-error (set-entity-deleted-status d 9999 t))))

;;; --- symbol tables -----------------------------------------------

(test table-records
  (let ((d (make-drawing)))
    (add-table-record d (make-symbol-table-record
                         :kind :layer :name "WALLS"
                         :data '((0 . "LAYER") (2 . "WALLS") (62 . 1))))
    (is (string= "WALLS" (symbol-table-record-name (find-table-record d :layer "WALLS"))))
    (is (string= "WALLS" (symbol-table-record-name (find-table-record d :layer "walls")))) ; case-insensitive
    (is (equal '(62 . 1) (assoc 62 (table-record-dxf (find-table-record d :layer "WALLS")))))
    (let ((names '()))
      (map-table-records (lambda (r) (push (symbol-table-record-name r) names)) d :layer)
      (is (equal '("WALLS") names)))
    (is (eq t (remove-table-record d :layer "WALLS")))
    (is (null (find-table-record d :layer "WALLS")))))

;;; --- dictionaries ------------------------------------------------

(test dictionary-put-get-remove
  (let* ((d (make-drawing))
         (nod (drawing-dictionary d)))
    (is (dictionary-p nod))
    (dictionary-put nod "ACAD_GROUP" "2F")
    (is (string= "2F" (dictionary-get nod "ACAD_GROUP")))
    (is (null (dictionary-get nod "MISSING")))
    (let ((pairs '()))
      (map-dictionary (lambda (k v) (push (cons k v) pairs)) nod)
      (is (equal '(("ACAD_GROUP" . "2F")) pairs)))
    (is (eq t (dictionary-remove nod "ACAD_GROUP")))
    (is (null (dictionary-get nod "ACAD_GROUP")))))

;;; --- header variables --------------------------------------------

(test header-variables-ensure-get-set
  (let ((d (make-drawing)))
    (is (null (drawing-variable d "CLAYER")))
    (is (null (set-drawing-variable d "CLAYER" "0")))   ; unknown -> nil, no create
    (let ((cell (ensure-drawing-variable d "CLAYER" :kind :string :value "0")))
      (is (sysvar-cell-p cell))
      (is (string= "0" (drawing-variable d "CLAYER")))
      (is (string= "WALLS" (set-drawing-variable d "CLAYER" "WALLS")))
      (is (string= "WALLS" (drawing-variable d "clayer"))))  ; case-insensitive
    ;; read-only honoured unless :force
    (ensure-drawing-variable d "HANDSEED" :kind :string :value "10" :read-only-p t)
    (signals drawing-error (set-drawing-variable d "HANDSEED" "20"))
    (is (string= "20" (set-drawing-variable d "HANDSEED" "20" :force t)))
    (let ((names '()))
      (map-variables (lambda (c) (push (sysvar-cell-name c) names)) d)
      (is (= 2 (length names))))))

;;; --- copy-drawing deep independence ------------------------------

(test copy-drawing-is-independent
  (let* ((d (make-drawing :name "orig.dwg")))
    (add-entity d '((0 . "LINE") (8 . "0")))
    (ensure-drawing-variable d "CLAYER" :value "0")
    (let ((c (copy-drawing d)))
      (is (string= "orig.dwg" (drawing-name c)))
      (is (= 1 (drawing-entity-count c)))
      ;; mutate the original; the copy is unaffected
      (modify-entity d 16 '((0 . "LINE") (8 . "CHANGED")))
      (set-drawing-variable d "CLAYER" "CHANGED")
      (is (equal '(8 . "0") (assoc 8 (entity-dxf (find-entity c 16)))))
      (is (string= "0" (drawing-variable c "CLAYER"))))))

;;; --- restore-drawing: the undo of a database ---------------------

(test restore-drawing-puts-back-the-snapshot-in-place
  (let ((d (make-drawing)))
    (add-entity d '((0 . "LINE") (8 . "0")))
    (ensure-drawing-variable d "CLAYER" :value "0")
    (ensure-drawing-variable d "OSMODE" :value 0)
    (let ((snapshot (copy-drawing d))
          (line (find-entity d 16)))
      (modify-entity d 16 '((0 . "LINE") (8 . "CHANGED")))
      (add-entity d '((0 . "CIRCLE") (8 . "0")))
      (let ((circle (find-entity d 17))
            (seed (drawing-handle-seed d)))
        (set-drawing-variable d "CLAYER" "CHANGED")
        (set-drawing-variable d "OSMODE" 3)
        (is (eq d (restore-drawing d snapshot
                                   :header-variable-p (lambda (name)
                                                        (string-equal name "CLAYER")))))
        ;; The surviving entity is the same object, with its old data.
        (is (eq line (find-entity d 16)))
        (is (equal '(8 . "0") (assoc 8 (entity-dxf line))))
        ;; The new one is gone, and a stale reference reads as erased.
        (is (null (find-entity d 17 :include-deleted t)))
        (is (entity-handle-deleted-p circle))
        (is (= 1 (drawing-entity-count d)))
        ;; Handles are not reused.
        (is (= seed (drawing-handle-seed d)))
        ;; Only the variables the predicate accepts are restored.
        (is (string= "0" (drawing-variable d "CLAYER")))
        (is (eql 3 (drawing-variable d "OSMODE")))))))

;;; --- drawing merge (DXFIN) ---------------------------------------

(test merge-drawing-into-reconciles-tables-and-copies-entities
  ;; DXFIN-style merge: new named records are brought in, same-named records
  ;; of the target win, model-space entities are copied with fresh handles,
  ;; and no merged entity keeps a stale owner (330) from the source.
  (let ((source (make-drawing))
        (target (make-drawing)))
    (add-table-record target (make-symbol-table-record
                              :kind :layer :name "0"
                              :data '((2 . "0") (70 . 0) (62 . 7))))
    (add-entity target '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
    ;; source: a colliding "0" (target must win) and a new layer "IMPORTED".
    (add-table-record source (make-symbol-table-record
                              :kind :layer :name "0"
                              :data '((2 . "0") (70 . 0) (62 . 5))))
    (add-table-record source (make-symbol-table-record
                              :kind :layer :name "IMPORTED"
                              :data '((2 . "IMPORTED") (70 . 0) (62 . 1))))
    (add-entity source '((0 . "CIRCLE") (8 . "IMPORTED") (10 5.0 5.0 0.0) (40 . 2.0)))
    (add-entity source '((0 . "LINE") (8 . "IMPORTED") (10 0.0 0.0 0.0) (11 9.0 9.0 0.0)))
    (let ((added (merge-drawing-into target source)))
      (is (= 2 added))
      (is (find-table-record target :layer "IMPORTED"))
      (is (eql 1 (cdr (assoc 62 (table-record-dxf
                                 (find-table-record target :layer "IMPORTED"))))))
      ;; existing record wins: target's "0" keeps colour 7, not the source's 5.
      (is (eql 7 (cdr (assoc 62 (table-record-dxf
                                 (find-table-record target :layer "0"))))))
      (is (= 3 (drawing-entity-count target)))
      (let ((handles '()) (imported 0) (stale-owner nil))
        (map-entities (lambda (e)
                        (push (entity-handle-string e) handles)
                        (when (equal "IMPORTED" (cdr (assoc 8 (entity-dxf e))))
                          (incf imported))
                        (when (assoc 330 (entity-dxf e))
                          (setf stale-owner t)))
                      target)
        (is (= 2 imported))
        (is (null stale-owner))
        ;; fresh, collision-free handles.
        (is (= (length handles)
               (length (remove-duplicates handles :test #'equal))))))))

(test merge-drawing-into-brings-a-new-block-and-resolves-inserts
  ;; A new block definition is brought in with its owned entities, and an
  ;; INSERT of it (model space) is copied -- the INSERT resolves by name
  ;; because the block came across first. (Realistic DXF serialisation of a
  ;; merge is exercised end to end by the cador DXFIN command test, whose
  ;; source records come through the reader.)
  (let ((target (read-drawing (drawing-template-path)))
        (source (make-drawing)))
    (add-table-record source (make-symbol-table-record
                              :kind :block-record :name "WIDGET"
                              :data '((0 . "BLOCK_RECORD") (2 . "WIDGET") (70 . 0))))
    (add-block source "WIDGET" '((0 . "BLOCK") (2 . "WIDGET") (70 . 0) (10 0.0 0.0 0.0)))
    (add-entity source '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))
                :block "WIDGET")
    (add-entity source '((0 . "INSERT") (2 . "WIDGET") (8 . "0") (10 3.0 3.0 0.0)))
    (let ((before (drawing-entity-count target)))
      (merge-drawing-into target source)
      (is (find-block target "WIDGET"))
      (is (find-table-record target :block-record "WIDGET"))
      (is (= 1 (length (block-entities target "WIDGET"))))
      ;; the model-space INSERT was copied (block LINE + INSERT = 2 added).
      (is (= (+ before 2) (drawing-entity-count target))))))

(test make-drawing-from-template-degrades-to-empty-when-template-unresolvable
  ;; A delivered image may lack the ASDF system registry (the frozen cadgui shell
  ;; before clautolisp 2.5.253 hit exactly this): DRAWING-TEMPLATE-PATH then returns
  ;; NIL instead of signaling MISSING-COMPONENT, and MAKE-DRAWING-FROM-TEMPLATE must
  ;; fall back to an empty drawing rather than abort its caller (cadgui-make-workspace,
  ;; which otherwise never starts the MDI driver and nothing draws).
  (let ((d (make-drawing-from-template :template nil :name "Fallback.dwg")))
    (is (not (null d)))
    (is (string= "Fallback.dwg" (drawing-name d)))))

;;; --- block extraction (WBLOCK) -----------------------------------

(test block-to-drawing-extracts-a-block-as-a-standalone-drawing
  ;; WBLOCK's "Block" source: the block's entities become the MODEL SPACE of a
  ;; new drawing (the block itself is not carried -- it is exploded into model
  ;; space), and the symbol tables the entities reference come across.
  (let ((source (read-drawing (drawing-template-path))))
    (add-table-record source (make-symbol-table-record
                              :kind :block-record :name "WIDGET"
                              :data '((0 . "BLOCK_RECORD") (2 . "WIDGET") (70 . 0))))
    (add-block source "WIDGET" '((0 . "BLOCK") (2 . "WIDGET") (70 . 0) (10 0.0 0.0 0.0)))
    (add-table-record source (make-symbol-table-record
                              :kind :layer :name "GEOM"
                              :data '((0 . "LAYER") (100 . "AcDbSymbolTableRecord")
                                      (100 . "AcDbLayerTableRecord") (2 . "GEOM")
                                      (70 . 0) (62 . 2))))
    (add-entity source '((0 . "LINE") (8 . "GEOM") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))
                :block "WIDGET")
    (add-entity source '((0 . "CIRCLE") (8 . "GEOM") (10 2.0 2.0 0.0) (40 . 1.0))
                :block "WIDGET")
    (let ((out (block-to-drawing source "WIDGET")))
      (let ((geom 0))
        (map-entities (lambda (e)
                        (when (equal "GEOM" (cdr (assoc 8 (entity-dxf e))))
                          (incf geom)))
                      out)
        (is (= 2 geom)))
      ;; the referenced layer came across; the block itself did not.
      (is (find-table-record out :layer "GEOM"))
      (is (null (find-block out "WIDGET")))
      ;; and they are model-space entities now, not owned by WIDGET.
      (is (= 0 (length (block-entities out "WIDGET")))))
    (signals drawing-error (block-to-drawing source "NOSUCH"))))

;;; --- condition slots ---------------------------------------------

(test drawing-error-carries-context
  (let ((d (make-drawing)))
    (handler-case (entity-deleted-status d 9999)
      (drawing-error (e)
        (is (eq d (drawing-error-drawing e)))
        (is (eql 9999 (drawing-error-handle e)))))))
