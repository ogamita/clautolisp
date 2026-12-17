(in-package #:clautolisp.cador)

;;;; Constructor + snapshot helpers for cador.
;;;;
;;;; Phase 9 deliverable. The `cador` class itself is defined in
;;;; model.lisp; this file ties together the populate-* helpers and
;;;; provides the test-friendly constructor and snapshot/restore
;;;; primitives the implementation roadmap calls for.

(defun make-cador (&key (name "cador")
                              (populate-tables-p t)
                              (populate-sysvars-p t)
                              seed-drawing-p
                              prompt-stream)
  "Build a fresh cador. By default the standard AutoCAD symbol
tables and the conservative sysvar subset are populated; pass
:populate-tables-p nil or :populate-sysvars-p nil for a bare
host (e.g. for empty-fixture tests).

SEED-DRAWING-P controls the active document. It defaults to NIL --
a bare empty drawing -- which keeps unit-test fixtures minimal and
predictable (and fast: no template is parsed). The PRODUCT hosts
cador / cadtui / cadgui pass :seed-drawing-p T, so a real session
opens the SEEDED startup document (%STARTUP-DRAWING: the standard
symbol tables and model / paper space block definitions a DWG round
trip needs). Only the nihil host starts empty. A test that needs the
seeded structure passes :seed-drawing-p T explicitly.

PROMPT-STREAM, if supplied, is the input source the headless
interactive prompts will read from."
  (let ((host (make-instance 'cador :name name)))
    ;; Seed BEFORE populating: cador's sysvars and symbol tables live in the
    ;; ACTIVE drawing (cador-sysvars / cador-tables delegate to its header /
    ;; tables). So the seeded drawing must be the active one when the defaults
    ;; are installed, or populate-default-* would fill the discarded bare
    ;; drawing and the seeded template -- whose header carries only the ~251
    ;; vars a real DXF names, not cador's full catalogue -- would be missing
    ;; USERS1 and the rest. populate-default-{tables,sysvars} FILL GAPS over
    ;; whatever the template already carries (never clobbering its structural
    ;; values, e.g. HANDSEED), so the union is: template structure + the full
    ;; sysvar / table catalogue.
    (when seed-drawing-p
      (setf (cador-active-drawing host) (%startup-drawing)))
    (when populate-tables-p (populate-default-tables host))
    (when populate-sysvars-p (populate-default-sysvars host))
    (when prompt-stream
      (setf (cador-prompt-stream host) prompt-stream))
    host))

;;; --- Snapshot / restore ----------------------------------------
;;;
;;; The serialised form is a property list that can be read /
;;; written via the host CL printer. It captures only the
;;; AutoLISP-visible state: entities, picksets, table records,
;;; named-object dictionary entries, and sysvars. The display log
;;; and prompt streams are *not* part of the snapshot — tests that
;;; care about those compare them separately.

(defun snapshot-table (table render-value)
  (let ((entries '()))
    (maphash (lambda (k v)
               (push (cons k (funcall render-value v)) entries))
             table)
    (sort entries (lambda (a b)
                    (string< (princ-to-string (car a))
                             (princ-to-string (car b)))))))

(defun snapshot-entity (entity)
  (list :id        (princ-to-string (entity-handle-id entity))
        :kind      (entity-handle-kind entity)
        :block     (entity-handle-block entity)
        :layer     (entity-handle-layer entity)
        :data      (entity-handle-data entity)
        :deleted-p (entity-handle-deleted-p entity)))

(defun snapshot-pickset (pickset)
  (list :id      (princ-to-string (pickset-id pickset))
        :members (mapcar (lambda (e) (princ-to-string (entity-handle-id e)))
                         (pickset-members pickset))))

(defun snapshot-table-record (record)
  (list :id   (princ-to-string (symbol-table-record-id record))
        :kind (symbol-table-record-kind record)
        :name (symbol-table-record-name record)
        :data (symbol-table-record-data record)))

(defun snapshot-sysvar (cell)
  (list :name (sysvar-cell-name cell)
        :kind (sysvar-cell-kind cell)
        :value (sysvar-cell-value cell)
        :read-only-p (sysvar-cell-read-only-p cell)
        :host-derived-p (sysvar-cell-host-derived-p cell)
        :scope (sysvar-cell-scope cell)))

(defun cador-snapshot (host)
  "Return a serialisable snapshot of HOST's host-visible state. The
value is a property list suitable for round-trip through ~prin1~ /
~read~ (with ~with-standard-io-syntax~)."
  (let* ((entity-snapshot
          (snapshot-table (cador-entities host) #'snapshot-entity))
         (pickset-snapshot
          (snapshot-table (cador-picksets host) #'snapshot-pickset))
         (tables-snapshot
          (let ((acc '()))
            (maphash
             (lambda (kind per-kind)
               (push (cons kind
                           (snapshot-table per-kind #'snapshot-table-record))
                     acc))
             (cador-tables host))
            (sort acc (lambda (a b) (string< (symbol-name (car a))
                                              (symbol-name (car b)))))))
         (sysvars-snapshot
          (snapshot-table (cador-sysvars host) #'snapshot-sysvar)))
    (list :name (host-name host)
          :entities entity-snapshot
          :picksets pickset-snapshot
          :tables tables-snapshot
          :sysvars sysvars-snapshot
          :pickfirst (and (cador-pickfirst host)
                          (princ-to-string
                           (pickset-id (cador-pickfirst host)))))))

(defun cador-restore (host snapshot)
  "Restore HOST from a snapshot produced by cador-snapshot.
Mutates HOST in place; returns HOST. Existing state is *replaced*,
not merged: the entities / picksets / tables / sysvars hash-tables
are cleared first."
  ;; Clear.
  (clrhash (cador-entities host))
  (clrhash (cador-picksets host))
  (let ((tables (cador-tables host)))
    (maphash (lambda (k per-kind)
               (declare (ignore k))
               (clrhash per-kind))
             tables)
    (clrhash tables))
  (clrhash (cador-sysvars host))
  (setf (cador-pickfirst host) nil)
  ;; Restore.
  (let ((entity-by-id (make-hash-table :test #'equal)))
    (dolist (pair (getf snapshot :entities))
      (let* ((plist (cdr pair))
             (id-string (getf plist :id))
             (handle (make-entity-handle
                      :kind      (getf plist :kind)
                      :block     (getf plist :block)
                      :layer     (getf plist :layer)
                      :data      (getf plist :data)
                      :deleted-p (getf plist :deleted-p))))
        (setf (gethash id-string entity-by-id) handle
              (gethash (entity-handle-id handle)
                       (cador-entities host))
              handle)))
    (dolist (pair (getf snapshot :picksets))
      (let* ((plist   (cdr pair))
             (members (mapcar (lambda (id)
                                (gethash id entity-by-id))
                              (getf plist :members)))
             (set     (make-pickset :members members)))
        (setf (gethash (pickset-id set) (cador-picksets host)) set))))
  (dolist (pair (getf snapshot :tables))
    (let ((kind (car pair)))
      (dolist (record-pair (cdr pair))
        (let* ((plist  (cdr record-pair))
               (record (make-symbol-table-record
                        :kind (or (getf plist :kind) kind)
                        :name (getf plist :name)
                        :data (getf plist :data))))
          (cador-add-table-record host record)))))
  (dolist (pair (getf snapshot :sysvars))
    (let* ((plist (cdr pair))
           (cell  (make-sysvar-cell
                   :name           (getf plist :name)
                   :kind           (getf plist :kind)
                   :value          (getf plist :value)
                   :read-only-p    (getf plist :read-only-p)
                   :host-derived-p (getf plist :host-derived-p)
                   :scope          (getf plist :scope))))
      (setf (gethash (sysvar-cell-name cell) (cador-sysvars host)) cell)))
  host)
