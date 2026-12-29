(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;; --- Phase 10: entity API on cador -----------------------------

(defun make-line-data (&key (layer "0") (start '(0.0d0 0.0d0 0.0d0)) (end '(1.0d0 1.0d0 0.0d0)))
  (list (cons 0 "LINE")
        (cons 8 layer)
        (cons 10 start)
        (cons 11 end)))

(defun %model-space-record (mock)
  "Model space's BLOCK_RECORD: the owner a main-space entity's 330 names --
the 330 of the BLOCK entity (tblobjname \"BLOCK\" \"*Model_Space\") returns
\(cador-entget-subclass-layout-and-record-pointers, item 4)."
  (cdr (assoc 330 (host-entget mock (host-tblobjname mock "BLOCK" "*Model_Space")))))

(test entmake-allocates-handle-and-injects-bookkeeping
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data))))
    (is (consp data))
    ;; First entry is the (-1 . ENAME) injected by the host.
    (let ((head (first data)))
      (is (and (consp head) (eql -1 (car head))))
      (is (typep (cdr head) 'autolisp-ename)))
    ;; Then the vendors' header (cador-entget-owner-and-header-layout; the
    ;; default dialect follows AutoCAD 2022, measured): (0 . TYPE), the
    ;; owner (330 . <model space BLOCK_RECORD>), then (5 . HANDLE). The host
    ;; wraps string values as autolisp-strings at the boundary (REVIEW-1);
    ;; the drawing stores a pure CL string.
    (is (equal '(-1 0 330 5) (mapcar #'car (subseq data 0 4))))
    (let ((five (fourth data)))
      (is (typep (cdr five) 'autolisp-string))
      ;; the handle the ename denotes (table records took the first ones)
      (is (string= (autolisp-ename-value (cdr (first data)))
                   (autolisp-string-value (cdr five)))))
    (is (same-p (%model-space-record mock) (cdr (third data))))
    ;; entlast surfaces the same ename as the entry just made.
    (let ((last-ename (host-entlast mock)))
      (is (typep last-ename 'autolisp-ename))
      (is (same-p (cdr (first data)) last-ename)))))

(test entget-returns-the-stored-data-list
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data)))
         (ename (cdr (first data)))
         (round-trip (host-entget mock ename)))
    (is (consp round-trip))
    ;; entget now reconstructs the AutoLISP view at the boundary
    ;; (REVIEW-1), so it is a fresh list each call — equal in content,
    ;; not eq, to entmake's return.
    (is (not (same-p data round-trip)))
    (is (equalp data round-trip))
    ;; Group code 8 (layer) survives the round trip, wrapped as an
    ;; autolisp-string.
    (is (string= "0" (autolisp-string-value (cdr (assoc 8 round-trip)))))))

(test entget-on-deleted-entity-returns-nil
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data)))
         (ename (cdr (first data))))
    (host-entdel mock ename)
    (is (null (host-entget mock ename)))))

(test entdel-toggles-undelete
  ;; Calling entdel a second time un-deletes the entity, mirroring
  ;; AutoLISP's documented within-command toggle behaviour.
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data)))
         (ename (cdr (first data))))
    (host-entdel mock ename)
    (is (null (host-entget mock ename)))
    (host-entdel mock ename)
    (is (consp (host-entget mock ename)))))

(test entmod-replaces-data-and-keeps-bookkeeping
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data)))
         (ename (cdr (first data))))
    ;; Build a new data list that changes the layer to "Mine".
    (let ((updated (cons (cons -1 ename)
                         (list (cons 0 "LINE")
                               (cons 8 "Mine")
                               (cons 10 '(0.0d0 0.0d0 0.0d0))
                               (cons 11 '(2.0d0 2.0d0 0.0d0))))))
      (host-entmod mock updated)
      (let ((after (host-entget mock ename)))
        (is (string= "Mine" (autolisp-string-value (cdr (assoc 8 after)))))
        ;; The host still injected its (-1 . ename) and (5 . handle), in
        ;; the vendors' header order, and the round trip stored no
        ;; synthesized owner: the view's 330 is still the synthesized one.
        (is (equal '(-1 0 330 5) (mapcar #'car (subseq after 0 4))))
        (is (null (find 330 (clautolisp.drawing:entity-handle-data
                             (clautolisp.cador::cador-find-entity-by-handle
                              mock (autolisp-ename-value ename)))
                        :key (lambda (p) (and (consp p) (car p))))))))))

(test entlast-and-entnext-walk-creation-order
  (let* ((mock (make-cador))
         (a (cdr (first (host-entmake mock (make-line-data :layer "L1")))))
         (b (cdr (first (host-entmake mock (make-line-data :layer "L2")))))
         (c (cdr (first (host-entmake mock (make-line-data :layer "L3"))))))
    (is (same-p c (host-entlast mock)))
    (is (same-p a (host-entnext mock nil)))
    (is (same-p b (host-entnext mock a)))
    (is (same-p c (host-entnext mock b)))
    ;; consecutive handles, in creation order
    (is (= (1+ (parse-integer (autolisp-ename-value a) :radix 16))
           (parse-integer (autolisp-ename-value b) :radix 16)))
    ;; Past the end -> nil.
    (is (null (host-entnext mock c)))))

(test entlast-skips-deleted-entities
  (let* ((mock (make-cador))
         (a (cdr (first (host-entmake mock (make-line-data :layer "L1")))))
         (b (cdr (first (host-entmake mock (make-line-data :layer "L2"))))))
    (host-entdel mock b)
    ;; Each call returns a fresh ENAME wrapper around the same hex
    ;; handle string; compare by value, not identity.
    (let ((last (host-entlast mock)))
      (is (typep last 'autolisp-ename))
      (is (string= (autolisp-ename-value a)
                   (autolisp-ename-value last))))))

(test handent-resolves-known-handle
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data)))
         (handle (cdr (assoc 5 data)))           ; an autolisp-string now
         (ename (host-handent mock handle)))
    (is (typep ename 'autolisp-ename))
    (is (string= (autolisp-string-value handle) (autolisp-ename-value ename)))
    (is (null (host-handent mock "DEADBEEF")))))

(test entupd-returns-ename-for-live-entity-and-nil-for-deleted
  (let* ((mock (make-cador))
         (data (host-entmake mock (make-line-data)))
         (ename (cdr (first data))))
    (is (same-p ename (host-entupd mock ename)))
    (host-entdel mock ename)
    (is (null (host-entupd mock ename)))))

(test entmake-rejects-data-without-group-zero
  ;; Vendor parity: ENTMAKE on a group-code list that does not describe
  ;; a creatable entity (here: no (0 . "TYPE") marker) returns nil — it
  ;; does NOT raise. The builtin maps that nil to ERRNO 36.
  (let ((mock (make-cador)))
    (is (null (host-entmake mock '((8 . "0") (10 0 0 0)))))))

(test entmake-rejects-family-missing-required-code
  ;; CIRCLE requires the 40 (radius) group; omitting it fails the create.
  (let ((mock (make-cador)))
    (is (null (host-entmake mock (list (cons 0 "CIRCLE")
                                       (cons 10 '(0.0d0 0.0d0 0.0d0))))))
    ;; With the radius it succeeds.
    (is (consp (host-entmake mock (list (cons 0 "CIRCLE")
                                        (cons 10 '(0.0d0 0.0d0 0.0d0))
                                        (cons 40 1.0d0)))))))

(test entmakex-returns-ename-not-list
  ;; The distinguishing ENTMAKEX contract (issue entmakex-returns-list):
  ;; ENTMAKEX hands back the new entity's ENAME, feedable straight into
  ;; entget / entmod / entdel — NOT the entget-style DXF list.
  (let* ((mock (make-cador))
         (result (host-entmakex mock (make-line-data))))
    (is (typep result 'autolisp-ename))
    ;; The ename resolves: entget on it round-trips a data list.
    (is (consp (host-entget mock result)))
    ;; It is the same entity entlast reports.
    (is (string= (autolisp-ename-value result)
                 (autolisp-ename-value (host-entlast mock))))))

(test entmakex-defaults-layer-and-stamps-subclass
  ;; ENTMAKEX normalises: a LINE with no (8 . layer) gets the "0"
  ;; default, and the AcDbEntity/AcDbLine subclass markers appear.
  (let* ((mock (make-cador))
         (ename (host-entmakex mock (list (cons 0 "LINE")
                                          (cons 10 '(0.0d0 0.0d0 0.0d0))
                                          (cons 11 '(1.0d0 1.0d0 0.0d0)))))
         (data (host-entget mock ename)))
    (is (string= "0" (autolisp-string-value (cdr (assoc 8 data)))))
    (is (member "AcDbLine"
                (loop for (code . val) in data
                      when (and (eql code 100) (typep val 'autolisp-string))
                        collect (autolisp-string-value val))
                :test #'string=))))

(test entget-rejects-non-ename
  (let ((mock (make-cador)))
    (handler-case
        (host-entget mock "not-an-ename")
      (autolisp-runtime-error (condition)
        (is (eq :invalid-ename
                (autolisp-runtime-error-code condition)))))))

;;; --- XData (extended data) filtering -----------------------------

(defun %assoc-code (code data)
  (find-if (lambda (p) (and (consp p) (eql code (car p)))) data))

(test entget-suppresses-xdata-without-applist-and-returns-it-with
  ;; entget without an application list hides xdata; with a matching
  ;; application name it appends the (-3 ...) group; a non-matching name
  ;; yields no xdata.
  (let* ((mock (make-cador))
         (ename (host-entmakex mock (make-line-data))))
    ;; Attach xdata via entmod (the -1 head names the entity).
    (host-entmod mock
                 (list (cons -1 ename)
                       (cons 0 "LINE")
                       (cons 10 '(0.0d0 0.0d0 0.0d0))
                       (cons 11 '(1.0d0 1.0d0 0.0d0))
                       (cons -3 (list (list (make-autolisp-string "MYAPP")
                                            (cons 1000 (make-autolisp-string "tag"))
                                            (cons 1070 7))))))
    ;; No applist -> no (-3 ...) cell.
    (is (null (%assoc-code -3 (host-entget mock ename))))
    ;; Matching applist -> the (-3 ...) cell appears.
    (let* ((data (host-entget mock ename
                              (list (make-autolisp-string "MYAPP"))))
           (xd (%assoc-code -3 data)))
      (is (not (null xd)))
      (let ((grp (first (cdr xd))))
        (is (string= "MYAPP" (autolisp-string-value (first grp))))
        (is (string= "tag" (autolisp-string-value (cdr (assoc 1000 (rest grp))))))))
    ;; Non-matching applist -> no xdata surfaced.
    (is (null (%assoc-code -3 (host-entget mock ename
                                           (list (make-autolisp-string "OTHER"))))))
    ;; Wildcard "*" surfaces all.
    (is (not (null (%assoc-code -3 (host-entget mock ename
                                                (list (make-autolisp-string "*")))))))))

;;; --- Complex-entity subentity ownership (group 330) --------------

(test entmake-sequence-links-subentity-owners-and-entnext-walks-them
  ;; A POLYLINE opens a run; its VERTEX subentities get their owner
  ;; (330) set to the polyline handle; the SEQEND closes the run.
  ;; ENTNEXT walks header -> vertices -> seqend in creation order.
  (let* ((mock (make-cador))
         (poly (host-entmakex mock (list (cons 0 "POLYLINE") (cons 70 1))))
         (poly-handle (autolisp-ename-value poly))
         (v1 (host-entmakex mock (list (cons 0 "VERTEX")
                                       (cons 10 '(0.0d0 0.0d0 0.0d0)))))
         (v2 (host-entmakex mock (list (cons 0 "VERTEX")
                                       (cons 10 '(1.0d0 0.0d0 0.0d0)))))
         (seq (host-entmakex mock (list (cons 0 "SEQEND")))))
    ;; Each VERTEX's 330 owner is the polyline -- as an ENAME, EQ to the
    ;; polyline's own ename (a DXF pointer code; entget never returns a
    ;; handle string there).
    (dolist (v (list v1 v2))
      (let ((owner (cdr (assoc 330 (host-entget mock v)))))
        (is (typep owner 'autolisp-ename))
        (is (same-p poly owner))
        (is (string= poly-handle (autolisp-ename-value owner)))))
    ;; SEQEND is owned by the polyline too.
    (is (same-p poly (cdr (assoc 330 (host-entget mock seq)))))
    ;; A LINE created after the SEQEND is NOT owned by the POLYLINE (run
    ;; closed): its owner is model space's BLOCK_RECORD, as for any
    ;; main-space entity (cador-entget-owner-and-header-layout).
    (let ((line (host-entmakex mock (make-line-data))))
      (is (same-p (%model-space-record mock)
              (cdr (assoc 330 (host-entget mock line))))))
    ;; ENTNEXT walks the whole structure in creation order.
    (is (string= poly-handle (autolisp-ename-value (host-entnext mock nil))))
    (is (string= (autolisp-ename-value v1)
                 (autolisp-ename-value (host-entnext mock poly))))
    (is (string= (autolisp-ename-value seq)
                 (autolisp-ename-value (host-entnext mock v2))))))

(test entmake-explicit-owner-330-is-respected
  ;; A caller-supplied 330 owner is not overwritten by the auto-linker.
  (let* ((mock (make-cador))
         (poly (host-entmakex mock (list (cons 0 "POLYLINE") (cons 70 1))))
         (v (host-entmakex mock (list (cons 0 "VERTEX")
                                      (cons 10 '(0.0d0 0.0d0 0.0d0))
                                      (cons 330 (make-autolisp-string "FADE"))))))
    (declare (ignore poly))
    ;; Stored as given; read back as the ENAME of that (dangling) handle.
    (let ((owner (cdr (assoc 330 (host-entget mock v)))))
      (is (typep owner 'autolisp-ename))
      (is (string= "FADE" (autolisp-ename-value owner)))
      ;; A pointer to no object: entget of it is NIL, no error.
      (is (null (host-entget mock owner))))))

;;; --- DXF pointer group codes come back as ENAMES ------------------
;;; (cador-entget-pointer-codes-are-handle-strings.issue: SCHMS saw
;;;  "ENTGET expects an ENAME, got \"41\"" when it entget-ed a 330.)

(defun %pointer-codes-in (view)
  "The (CODE . VALUE) pairs of VIEW whose CODE is a DXF pointer code."
  (remove-if-not (lambda (pair)
                   (and (consp pair) (integerp (car pair))
                        (or (<= 330 (car pair) 369) (<= 390 (car pair) 399)
                            (<= 480 (car pair) 481))))
                 view))

(test entget-owner-330-is-an-entgetable-ename
  (let* ((mock (make-cador))
         (poly (host-entmakex mock (list (cons 0 "POLYLINE") (cons 70 1))))
         (v (host-entmakex mock (list (cons 0 "VERTEX")
                                      (cons 10 '(0.0d0 0.0d0 0.0d0))))))
    (host-entmakex mock (list (cons 0 "SEQEND")))
    (let* ((owner (cdr (assoc 330 (host-entget mock v))))
           (owner-view (host-entget mock owner)))
      (is (typep owner 'autolisp-ename))
      (is (consp owner-view))
      (is (same-p poly (cdr (assoc -1 owner-view))))
      (is (string= "POLYLINE"
                   (autolisp-string-value (cdr (assoc 0 owner-view))))))))

(test entget-own-handle-5-and-xdata-1005-stay-strings
  (let* ((mock (make-cador))
         (target (host-entmakex mock (make-line-data)))
         (ename (host-entmakex
                 mock
                 (append (make-line-data)
                         (list (cons 105 (make-autolisp-string "1F"))
                               (cons 320 (make-autolisp-string "1F"))
                               (list -3 (list (make-autolisp-string "MYAPP")
                                              (cons 1005 (make-autolisp-string
                                                          (autolisp-ename-value target)))))))))
         (view (host-entget mock ename (list (make-autolisp-string "MYAPP")))))
    (is (typep (cdr (assoc 5 view)) 'autolisp-string))
    (is (typep (cdr (assoc 105 view)) 'autolisp-string))
    ;; 320-329 are arbitrary handle VALUES on AutoCAD (measured 2026-10-08;
    ;; BricsCAD makes them enames -- pointer-dialect-tests).
    (is (typep (cdr (assoc 320 view)) 'autolisp-string))
    (let* ((group (first (cdr (assoc -3 view))))
           (h (cdr (assoc 1005 (rest group)))))
      (is (typep h 'autolisp-string))
      (is (string= (autolisp-ename-value target) (autolisp-string-value h))))))

(test entget-converts-every-pointer-code-range
  (let* ((mock (make-cador))
         (target (host-entmakex mock (make-line-data)))
         (h (autolisp-ename-value target))
         (codes '(330 339 340 349 350 359 360 369 390 399 480 481))
         (ename (host-entmakex
                 mock
                 (append (make-line-data)
                         (mapcar (lambda (c) (cons c (make-autolisp-string h)))
                                 codes))))
         (view (host-entget mock ename)))
    (dolist (c codes)
      (is (same-p target (cdr (assoc c view)))))
    (is (= (length codes) (length (%pointer-codes-in view))))))

(test entmake-and-entmod-accept-ename-and-string-pointers
  (let* ((mock (make-cador))
         (a (host-entmakex mock (make-line-data)))
         (b (host-entmakex mock (make-line-data)))
         ;; entmake with an ENAME pointer ...
         (e1 (host-entmakex mock (append (make-line-data) (list (cons 340 a)))))
         ;; ... and with a handle STRING pointer (compatibility).
         (e2 (host-entmakex mock (append (make-line-data)
                                         (list (cons 340 (make-autolisp-string
                                                          (autolisp-ename-value a))))))))
    (is (same-p a (cdr (assoc 340 (host-entget mock e1)))))
    (is (same-p a (cdr (assoc 340 (host-entget mock e2)))))
    ;; entget -> entmod round trip with the ENAME unchanged.
    (let ((data (host-entget mock e1)))
      (is (consp (host-entmod mock data)))
      (is (same-p a (cdr (assoc 340 (host-entget mock e1))))))
    ;; entmod re-pointing with an ENAME, then with a STRING.
    (let ((data (subst (cons 340 b) (assoc 340 (host-entget mock e1))
                       (host-entget mock e1) :test #'equalp)))
      (is (consp (host-entmod mock data)))
      (is (same-p b (cdr (assoc 340 (host-entget mock e1))))))
    (let ((data (subst (cons 340 (make-autolisp-string (autolisp-ename-value a)))
                       (assoc 340 (host-entget mock e1))
                       (host-entget mock e1) :test #'equalp)))
      (is (consp (host-entmod mock data)))
      (is (same-p a (cdr (assoc 340 (host-entget mock e1))))))))

(test entget-pointer-to-an-erased-object-stays-an-ename
  (let* ((mock (make-cador))
         (a (host-entmakex mock (make-line-data)))
         (e (host-entmakex mock (append (make-line-data) (list (cons 340 a))))))
    (host-entdel mock a)
    (let ((p (cdr (assoc 340 (host-entget mock e)))))
      (is (same-p a p))
      (is (null (host-entget mock p))))))

(test tblsearch-record-pointers-are-entgetable-enames
  (let* ((mock (make-cador))
         (x (host-entmakex mock (list (cons 0 "XRECORD")
                                      (cons 100 "AcDbXrecord")
                                      (cons 1 "plot-style"))))
         (owner (make-symbol-table-record
                 :id "7A" :kind :layer :name "PTR-OWNER"
                 :data '((0 . "LAYER") (2 . "PTR-OWNER") (70 . 0)))))
    (clautolisp.cador::cador-add-table-record mock owner)
    (clautolisp.cador::cador-add-table-record
     mock (make-symbol-table-record
           :id "7B" :kind :layer :name "PTR"
           :data (list (cons 0 "LAYER") (cons 5 "7B") (cons 330 "7A")
                       (cons 2 "PTR") (cons 70 0)
                       (cons 390 (autolisp-ename-value x)))))
    (dolist (view (list (host-tblsearch mock "LAYER" "PTR")
                        (host-entget mock (host-tblobjname mock "LAYER" "PTR"))))
      (let ((p330 (cdr (assoc 330 view)))
            (p390 (cdr (assoc 390 view))))
        (is (typep (cdr (assoc 5 view)) 'autolisp-string))
        (is (typep p330 'autolisp-ename))
        (is (same-p p330 (host-tblobjname mock "LAYER" "PTR-OWNER")))
        (is (string= "PTR-OWNER"
                     (autolisp-string-value (cdr (assoc 2 (host-entget mock p330))))))
        (is (same-p x p390))
        (is (string= "plot-style"
                     (autolisp-string-value (cdr (assoc 1 (host-entget mock p390))))))))
    ;; tblnext yields the same pointer view.
    (let ((found nil))
      (loop for r = (host-tblnext mock "LAYER" :rewind (not found))
            while r
            do (setf found t)
               (when (string= "PTR" (autolisp-string-value (cdr (assoc 2 r))))
                 (is (typep (cdr (assoc 330 r)) 'autolisp-ename))
                 (is (same-p x (cdr (assoc 390 r)))))))))

;;; --- ename EQ / EQUAL identity (ename-eq-identity.issue) ----------
;;;
;;; In AutoCAD / BricsCAD two enames that denote the SAME entity are EQ
;;; (and EQUAL): (same-p (entlast) (entlast)) is T, and the portable idioms
;;; (same-p ename (car sel)), (member ename enames) work. clautolisp interns
;;; enames per handle on the host so every producer yields the same EQ
;;; object; these tests pin that across all the producers.

(test ename-entlast-is-eq-across-calls
  (let ((mock (make-cador)))
    (host-entmakex mock (make-line-data))
    (is (same-p (host-entlast mock) (host-entlast mock)))
    (is (same-p (host-entlast mock) (host-entlast mock)))))

(test ename-entmakex-eq-to-entlast-and-entnext
  (let* ((mock (make-cador))
         (e (host-entmakex mock (make-line-data))))
    (is (same-p e (host-entlast mock)))
    (is (same-p e (host-entnext mock nil)))))

(test ename-entget-head-eq-to-producer
  (let* ((mock (make-cador))
         (e (host-entmakex mock (make-line-data)))
         (head (cdr (assoc -1 (host-entget mock e)))))
    (is (same-p e head))))

(test ename-handent-eq-to-producer
  (let* ((mock (make-cador))
         (e (host-entmakex mock (make-line-data)))
         (handle (cdr (assoc 5 (host-entget mock e)))))
    (is (same-p e (host-handent mock handle)))))

(test ename-ssname-eq-to-producer
  (let* ((mock (make-cador))
         (e (host-entmakex mock (make-line-data)))
         (set (host-ssget mock nil :mode (make-autolisp-string "X"))))
    (is (same-p e (host-ssname mock set 0)))
    (is (member e (list (host-ssname mock set 0)) :test #'same-p))))

(test ename-distinct-entities-are-not-eq
  ;; Interning must not conflate different handles.
  (let* ((mock (make-cador))
         (a (host-entmakex mock (make-line-data)))
         (b (host-entmakex mock (make-line-data))))
    (is (not (same-p a b)))
    (is (not (equal a b)))))

;;; --- the entget header: -1 0 5 [102 ...] 330 ----------------------
;;;
;;; cador-entget-owner-and-header-layout. BricsCAD V26 (entget-pointers
;;; probe section 10, job 17397066992) lists every object -1 0 5, then a
;;; dictionary member's {ACAD_REACTORS ...} group, then the owner 330;
;;; a main-space entity's owner is its space's BLOCK_RECORD.

(defun %stored-codes (mock ename)
  (mapcar (lambda (p) (and (consp p) (car p)))
          (clautolisp.drawing:entity-handle-data
           (clautolisp.cador::cador-find-entity-by-handle
            mock (autolisp-ename-value ename)))))

(test entget-round-trips-store-nothing-synthesized
  "(entmod (entget e)) and (entmake (cdr (entget e))) carry the
synthesized owner and reactor groups back in; neither may be stored."
  (let* ((mock (make-cador))
         (line (host-entmakex mock (make-line-data))))
    (host-entmod mock (host-entget mock line))
    (is (null (member 330 (%stored-codes mock line))))
    (is (equal '(-1 0 330 5) (mapcar #'car (subseq (host-entget mock line) 0 4))))
    (let ((copy (host-entmakex mock (rest (remove 5 (host-entget mock line)
                                               :key (lambda (p) (and (consp p) (car p))))))))
      (is (typep copy 'autolisp-ename))
      (is (null (member 330 (%stored-codes mock copy))))
      (is (same-p (%model-space-record mock)
              (cdr (assoc 330 (host-entget mock copy))))))))

(test entget-of-a-dictionary-member-has-the-reactor-group
  (let* ((mock (make-cador))
         (nod (host-namedobjdict mock))
         (x (make-xrecord-ename mock "z")))
    ;; Free: cador stores no owner (BricsCAD measured -1 0 5 100 ...; AutoCAD
    ;; lists an owner, -1 0 330 5 100 -- cador-entget-subclass-layout-and-
    ;; record-pointers).
    (is (equal '(-1 0 5 100) (mapcar #'car (subseq (host-entget mock x) 0 4))))
    (host-dictadd mock nod (mk-str "HDRK") x)
    (let ((view (host-entget mock x)))
      (is (equal '(-1 0 5 102 330 102 330 100)
                 (mapcar #'car (subseq view 0 8))))
      (is (string= "{ACAD_REACTORS" (autolisp-string-value (cdr (fourth view)))))
      (is (same-p nod (cdr (fifth view))))
      (is (same-p nod (cdr (seventh view))))
      ;; entmod of that view stores no reactor group, and the owner once.
      (host-entmod mock view)
      (let ((stored (%stored-codes mock x)))
        (is (null (member 102 stored)))
        (is (= 1 (count 330 stored))))
      (is (equal '(-1 0 5 102 330 102 330 100)
                 (mapcar #'car (subseq (host-entget mock x) 0 8)))))))

(test entmake-adds-symbol-table-records
  "ENTMAKE / ENTMAKEX of a symbol-table record (its type names a table and
it carries the AcDbSymbolTableRecord marker) add a row TBLSEARCH, TBLNEXT
and TBLOBJNAME find; ENTLAST does not move; a record without a name, or
whose name the table already has, is refused
(entmake-symbol-table-records.issue)."
  (let* ((mock (make-cador))
         (before (host-entlast mock))
         (view (host-entmake mock (list (cons 0 "LAYER")
                                        (cons 100 "AcDbSymbolTableRecord")
                                        (cons 100 "AcDbLayerTableRecord")
                                        (cons 2 "WALLS") (cons 70 0) (cons 62 1)
                                        (cons 6 "Continuous")))))
    (is (consp view))
    (is (same-p before (host-entlast mock)))
    (let ((found (host-tblsearch mock "LAYER" "WALLS")))
      (is (consp found))
      (is (eql 1 (cdr (assoc 62 found))))
      (is (null (assoc 100 found))))
    (let ((ename (host-tblobjname mock "LAYER" "WALLS")))
      (is (typep ename 'autolisp-ename))
      (is (consp (host-entget mock ename))))
    ;; the name is taken now
    (is (null (host-entmake mock (list (cons 0 "LAYER")
                                       (cons 100 "AcDbSymbolTableRecord")
                                       (cons 100 "AcDbLayerTableRecord")
                                       (cons 2 "WALLS") (cons 70 0)))))
    ;; no name
    (is (null (host-entmake mock (list (cons 0 "LAYER")
                                       (cons 100 "AcDbSymbolTableRecord")
                                       (cons 100 "AcDbLayerTableRecord")
                                       (cons 70 0)))))
    ;; TBLNEXT walks it
    (let ((names '()))
      (loop for record = (host-tblnext mock "LAYER" :rewind (null names))
            while record
            do (push (let ((n (cdr (assoc 2 record))))
                       (if (stringp n) n (autolisp-string-value n)))
                     names))
      (is (member "WALLS" names :test #'string=)))
    ;; ENTMAKEX returns the record's ename, the one TBLOBJNAME gives
    (dolist (spec '(("LTYPE" "AcDbLinetypeTableRecord" ((3 . "Dashy") (72 . 65) (73 . 0) (40 . 0d0)))
                    ("STYLE" "AcDbTextStyleTableRecord" ((40 . 0d0) (41 . 1d0) (3 . "txt")))
                    ("APPID" "AcDbRegAppTableRecord" ())
                    ("UCS" "AcDbUCSTableRecord" ((10 0d0 0d0 0d0) (11 1d0 0d0 0d0) (12 0d0 1d0 0d0)))))
      (destructuring-bind (type marker groups) spec
        (let ((ename (host-entmakex mock (append (list (cons 0 type)
                                                       (cons 100 "AcDbSymbolTableRecord")
                                                       (cons 100 marker)
                                                       (cons 2 "MADE") (cons 70 0))
                                                 groups))))
          (is (typep ename 'autolisp-ename) "~A" type)
          (is (same-p ename (host-tblobjname mock type "MADE")) "~A" type))))
    (is (same-p before (host-entlast mock)))))

(test entmake-table-record-without-markers-and-defaults
  "As on BricsCAD V25 / V27 (sr-probe.lsp section F, 2026-12-14): a LAYER
record needs no subclass marker, a LAYER made of its name alone is white
and Continuous, and a record without a name is refused for that reason."
  (let* ((mock (make-cador))
         (before (host-entlast mock)))
    (is (consp (host-entmake mock (list (cons 0 "LAYER") (cons 2 "NOMARK")
                                        (cons 70 0) (cons 62 2)
                                        (cons 6 "Continuous")))))
    (is (same-p before (host-entlast mock)))
    (let ((found (host-tblsearch mock "LAYER" "NOMARK")))
      (is (eql 2 (cdr (assoc 62 found)))))
    (is (consp (host-entmake mock (list (cons 0 "LAYER")
                                        (cons 100 "AcDbSymbolTableRecord")
                                        (cons 100 "AcDbLayerTableRecord")
                                        (cons 2 "MINIMAL") (cons 70 0)))))
    (let ((found (host-tblsearch mock "LAYER" "MINIMAL")))
      (is (eql 7 (cdr (assoc 62 found))))
      (let ((linetype (cdr (assoc 6 found))))
        (is (equal "Continuous" (if (stringp linetype)
                                    linetype
                                    (autolisp-string-value linetype)))
            "linetype ~S" linetype)))
    ;; an APPID gets no layer defaults
    (is (consp (host-entmake mock (list (cons 0 "APPID") (cons 2 "SRAPP") (cons 70 0)))))
    (is (null (assoc 62 (host-tblsearch mock "APPID" "SRAPP"))))
    (is (null (host-entmake mock (list (cons 0 "LAYER") (cons 70 0)))))
    (is (eq :table-record-no-name
            clautolisp.autolisp-runtime:*entmake-failure-reason*))))

(defun %tr-codes (view)
  "The group codes of a TBLSEARCH / ENTGET VIEW, after its 2 group."
  (mapcar #'car (rest (member 2 view :key #'car))))

(defun %tr-value (view code)
  (let ((v (cdr (assoc code view))))
    (if (typep v 'autolisp-string) (autolisp-string-value v) v)))

(test entmake-table-records-get-the-measured-defaults
  "A record ENTMAKE makes of its name alone holds its kind's defaults, in
the products' order, a given group in its place (BricsCAD V25.2 fr_FR ==
V27.1 en_US, tr-probe, 2026-12-14; entmake-symbol-table-records.issue)."
  (let ((mock (make-cador)))
    (dolist (spec '(("LAYER" (70 62 6))
                    ("LTYPE" (70 3 72 73 40))
                    ("STYLE" (70 40 41 50 71 42 3 4))
                    ("UCS" (70 10 11 12 79 146))
                    ("VIEW" (70 40 10 41 11 12 42 43 44 50 71 72))))
      (destructuring-bind (type codes) spec
        (is (consp (host-entmake mock (list (cons 0 type) (cons 2 "TRDEF")))) "~A" type)
        (is (equal codes (%tr-codes (host-tblsearch mock type "TRDEF"))) "~A" type)))
    ;; given groups take their default's place
    (host-entmake mock (list (cons 0 "STYLE") (cons 2 "TRFONT") (cons 70 0)
                             (cons 3 "arial.ttf")))
    (let ((found (host-tblsearch mock "STYLE" "TRFONT")))
      (is (equal '(70 40 41 50 71 42 3 4) (%tr-codes found)))
      (is (equal "arial.ttf" (%tr-value found 3)))
      (is (eql 0.2d0 (%tr-value found 40))))
    ;; values
    (let ((found (host-tblsearch mock "LTYPE" "TRDEF")))
      (is (eql 65 (%tr-value found 72)))
      (is (equal "" (%tr-value found 3))))
    (let ((found (host-tblsearch mock "UCS" "TRDEF")))
      (is (equal '(1d0 0d0 0d0) (%tr-value found 11)))
      ;; TBLSEARCH shows the elevation as an integer, ENTGET as a real
      (is (eql 0 (%tr-value found 146)))
      (is (eql 0d0 (%tr-value (host-entget mock (host-tblobjname mock "UCS" "TRDEF")) 146))))
    ;; a VIEW's ENTGET: 10 in 3D, 281 and 73 beyond TBLSEARCH's groups
    (let ((view (host-entget mock (host-tblobjname mock "VIEW" "TRDEF"))))
      (is (equal '(0d0 0d0 0d0) (%tr-value view 10)))
      (is (equal '(70 40 10 41 11 12 42 43 44 50 71 281 72 73) (%tr-codes view))))
    ;; an LTYPE's TBLSEARCH omits its 74 groups, its ENTGET shows them
    (host-entmake mock (list (cons 0 "LTYPE") (cons 2 "TRDASH") (cons 70 0)
                             (cons 3 "dash") (cons 72 65) (cons 73 2) (cons 40 0.75d0)
                             (cons 49 0.5d0) (cons 74 0) (cons 49 -0.25d0) (cons 74 0)))
    (is (equal '(70 3 72 73 40 49 49) (%tr-codes (host-tblsearch mock "LTYPE" "TRDASH"))))
    (is (equal '(70 3 72 73 40 49 74 49 74)
               (%tr-codes (host-entget mock (host-tblobjname mock "LTYPE" "TRDASH")))))
    ;; DIMSTYLE: TBLSEARCH shows (5 . "") and (340), ENTGET its own order
    (host-entmake mock (list (cons 0 "DIMSTYLE") (cons 2 "TRDIM")))
    (let ((found (host-tblsearch mock "DIMSTYLE" "TRDIM")))
      (is (equal "" (%tr-value found 5)))
      (is (member '(340) found :test #'equal))
      (is (eql 25.4d0 (%tr-value found 143)))
      (is (eql 3 (%tr-value found 287))))
    (let ((view (host-entget mock (host-tblobjname mock "DIMSTYLE" "TRDIM"))))
      (is (null (assoc 287 view)))
      (is (eql 2 (count 271 view :key #'car)))
      (is (eql 46 (%tr-value view 278))))
    ;; a VPORT takes the *Active view, then its own groups
    (host-entmake mock (list (cons 0 "VPORT") (cons 2 "TRVP")))
    (let ((codes (%tr-codes (host-tblsearch mock "VPORT" "TRVP"))))
      (is (equal '(70 10 11 12 13 14 15 16 17 40 41 42 43 44 50 51 71 72 73 74 75 76 77 78
                   65 110 111 112 79 146)
                 codes)))))

(test bricscad-vport-and-dimstyle-record-views
  "BricsCAD V25 / V27 (tr2-probe / tr3-probe, 2026-12-14): a new VPORT gets
fixed values (not the *Active view), 40 x 41 = 17.7567...; a VPORT's ENTGET
shows 10 .. 15 in 3D, 281 after 78, 348 (the VISUALSTYLE 2dWireframe) and
60 61 292 282 141 142 63 last -- the *Active's then a 361, its SUN --, its
TBLSEARCH the whole set in 2D (the *Active's too); a DIMSTYLE's ENTGET shows
its handle as 105 and a (5 . \"\") after its 4."
  (let ((mock (make-cador))
        (session (clautolisp.autolisp-runtime:evaluation-context-session
                  (clautolisp.autolisp-runtime:current-evaluation-context))))
    (unwind-protect
         (progn
           (clautolisp.autolisp-runtime:set-runtime-session-dialect
            session (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad-v27))
           (host-entmake mock (list (cons 0 "VPORT") (cons 2 "TRVP3")))
           (host-entmake mock (list (cons 0 "VPORT") (cons 2 "TRVP4") (cons 70 0)
                                    (list 12 1d0 2d0) (cons 40 5d0)))
           (let ((found (host-tblsearch mock "VPORT" "TRVP3")))
             (is (equal '(10.4299065420561d0 4.5d0) (%tr-value found 12)))
             (is (eql 9d0 (%tr-value found 40)))
             (is (< (abs (- 1.97297297285033d0 (%tr-value found 41))) 1d-12))
             (is (equal '(0.5d0 0.5d0) (%tr-value found 14)))
             (is (eql 0 (%tr-value found 76))))
           (let ((found (host-tblsearch mock "VPORT" "TRVP4")))
             (is (equal '(1d0 2d0) (%tr-value found 12)))
             (is (< (abs (- 3.55135135113059d0 (%tr-value found 41))) 1d-12)))
           (let ((view (host-entget mock (host-tblobjname mock "VPORT" "TRVP3"))))
             (is (equal '(10.4299065420561d0 4.5d0 0d0) (%tr-value view 12)))
             (is (equal '(70 10 11 12 13 14 15 16 17 40 41 42 43 44 50 51 71 72 73 74 75
                          76 77 78 281 65 110 111 112 79 146 348 60 61 292 282 141 142 63)
                        (%tr-codes view)))
             ;; its 348: the VISUALSTYLE 2dWireframe (tr2-probe, both products)
             (let ((style (host-entget mock (%tr-value view 348))))
               (is (equal "VISUALSTYLE" (%tr-value style 0)))
               (is (equal "2dWireframe" (%tr-value style 2)))))
           ;; the *Active: TBLSEARCH shows its whole set
           (let ((codes (%tr-codes (host-tblsearch mock "VPORT" "*Active"))))
             (is (equal '(70 10 11 12 13 14 15 16 17 40) (subseq codes 0 10)) "~S" codes)
             (is (equal '(65 110 111 112 79 146) (last codes 6)) "~S" codes))
           ;; the *Active's 41 (asp-probe) and its ENTGET's last 361, a SUN
           ;; it owns (ee4-probe, 2026-12-21)
           (let* ((active (host-tblobjname mock "VPORT" "*Active"))
                  (view (host-entget mock active))
                  (sun (host-entget mock (%tr-value view 361))))
             (is (< (abs (- 1.97297297d0 (%tr-value (host-tblsearch mock "VPORT" "*Active") 41))) 1d-8))
             (is (equal '(146 348 60 61 292 282 141 142 63 361) (last (%tr-codes view) 10))
                 "~S" (%tr-codes view))
             (is (equal "SUN" (%tr-value sun 0)))
             (is (same-p active (%tr-value sun 330)))
             (is (equal '(-1 0 5 330 100 90 290 63 421 40 291 91 92 292 70 71 280)
                        (mapcar #'car sun))
                 "~S" (mapcar #'car sun))
             (is (eql 2455826 (%tr-value sun 91)))
             (is (same-p (%tr-value view 361)
                        (%tr-value (host-entget mock active) 361))
                 "one SUN, made once"))
           (host-entmake mock (list (cons 0 "DIMSTYLE") (cons 2 "TRDIM3") (cons 70 0)))
           (let ((view (host-entget mock (host-tblobjname mock "DIMSTYLE" "TRDIM3"))))
             (is (equal '(-1 0 105 330 100 100 2 70 3 4 5 6 7 40)
                        (mapcar #'car (subseq view 0 14))))
             (is (equal "" (%tr-value view 5)))
             (is (= 77 (length view)))))
      (clautolisp.autolisp-runtime:set-runtime-session-dialect
       session (clautolisp.autolisp-reader:autolisp-dialect-clautolisp)))))

(test autocad-table-record-defaults-and-views
  "AutoCAD 2022 (accoreconsole fr, trm-probe / trm2-probe, 2026-12-21): a new
STYLE's 40 is 0.0; a new VPORT's 14 (1 1), 15 (0 0), 41 0.0, 74 1, its ENTGET
in 3D ending 348 60 61 292 282 141 142 63 421; a VIEW's 40 9.0 and 41 15.8893,
its TBLSEARCH with 110 111 112 79 146 after 72; a UCS's 146 a real; a
DIMSTYLE's ENTGET its 2 70, the groups not its defaults by code, its text
style's 340; a VPORT may repeat a name, the first staying."
  (let ((mock (make-cador))
        (session (clautolisp.autolisp-runtime:evaluation-context-session
                  (clautolisp.autolisp-runtime:current-evaluation-context))))
    (flet ((marked (type marker &rest groups)
             (list* (cons 0 type) (cons 100 "AcDbSymbolTableRecord") (cons 100 marker) groups)))
      (unwind-protect
           (progn
             (clautolisp.autolisp-runtime:set-runtime-session-dialect
              session (clautolisp.autolisp-reader:find-autolisp-dialect :autocad-2022))
             (is (host-entmake mock (marked "STYLE" "AcDbTextStyleTableRecord"
                                            (cons 2 "TMSTY") (cons 70 0))))
             (is (eql 0d0 (%tr-value (host-tblsearch mock "STYLE" "TMSTY") 40)))
             (is (host-entmake mock (marked "VPORT" "AcDbViewportTableRecord"
                                            (cons 2 "TMVP") (cons 70 0) (list 12 1d0 0d0))))
             ;; a second of the name is made; the first stays
             (is (host-entmake mock (marked "VPORT" "AcDbViewportTableRecord"
                                            (cons 2 "TMVP") (cons 70 0) (list 12 2d0 0d0))))
             (let ((found (host-tblsearch mock "VPORT" "TMVP")))
               (is (equal '(1d0 0d0) (%tr-value found 12)))
               (is (equal '(1d0 1d0) (%tr-value found 14)))
               (is (equal '(0d0 0d0) (%tr-value found 15)))
               (is (eql 0d0 (%tr-value found 41)))
               (is (eql 1 (%tr-value found 74))))
             (let ((view (host-entget mock (host-tblobjname mock "VPORT" "TMVP"))))
               (is (equal '(1d0 0d0 0d0) (%tr-value view 12)))
               (is (equal '(78 281 65 110 111 112 79 146 348 60 61 292 282 141 142 63 421)
                          (last (%tr-codes view) 17))
                   "~S" (%tr-codes view))
               (is (eql 1 (%tr-value view 292)))
               (is (eql 250 (%tr-value view 63))))
             ;; the *Active: TBLSEARCH its whole set, 41 1.76547842 (tr2-probe,
             ;; asp-probe); ENTGET without a 361 (ee4-probe, 2026-12-21)
             (let ((found (host-tblsearch mock "VPORT" "*Active"))
                   (view (host-entget mock (host-tblobjname mock "VPORT" "*Active"))))
               (is (equal '(70 10 11 12 13 14 15 16 17 40 41 42) (subseq (%tr-codes found) 0 12))
                   "~S" (%tr-codes found))
               (is (eql 1.76547842d0 (%tr-value found 41)))
               (is (equal '(63 421) (last (%tr-codes view) 2)) "~S" (%tr-codes view)))
             (is (host-entmake mock (marked "VIEW" "AcDbViewTableRecord"
                                            (cons 2 "TMVIEW") (cons 70 0))))
             (let ((found (host-tblsearch mock "VIEW" "TMVIEW")))
               (is (eql 9d0 (%tr-value found 40)))
               (is (eql 15.8893d0 (%tr-value found 41)))
               (is (equal '(72 110 111 112 79 146) (last (%tr-codes found) 6))
                   "~S" (%tr-codes found)))
             (is (host-entmake mock (marked "UCS" "AcDbUCSTableRecord"
                                            (cons 2 "TMUCS") (cons 70 0))))
             (is (eql 0d0 (%tr-value (host-tblsearch mock "UCS" "TMUCS") 146)))
             (is (host-entmake mock (marked "DIMSTYLE" "AcDbDimStyleTableRecord"
                                            (cons 2 "TMDIM") (cons 70 0) (cons 41 0.5d0)
                                            (cons 140 0.25d0) (cons 3 "pre") (cons 77 1)
                                            (cons 271 2))))
             (let ((view (host-entget mock (host-tblobjname mock "DIMSTYLE" "TMDIM")))
                   (style (host-tblobjname mock "STYLE" "Standard")))
               (is (equal '(-1 0 105 330 100 100 2 70 3 41 77 140 271 340)
                          (mapcar #'car view))
                   "~S" (mapcar #'car view))
               (is (same-p style (%tr-value view 340)))
               (is (same-p style (%tr-value (host-tblsearch mock "DIMSTYLE" "TMDIM") 340)))))
        (clautolisp.autolisp-runtime:set-runtime-session-dialect
         session (clautolisp.autolisp-reader:autolisp-dialect-clautolisp))))))

(test entmake-refuses-appid-without-flags-and-block-record-rows
  "An APPID without its 70 and a bare BLOCK_RECORD row are refused, the
latter with ERRNO 510 under BricsCAD when it has a 70 (V25 / V27, tr-probe,
2026-12-14); a block is defined by BLOCK ... ENDBLK."
  (let* ((mock (make-cador))
         (before (host-entlast mock)))
    (is (null (host-entmake mock (list (cons 0 "APPID") (cons 2 "TRNOFLAGS")))))
    (is (null (host-tblsearch mock "APPID" "TRNOFLAGS")))
    (is (null (host-entmake mock (list (cons 0 "BLOCK_RECORD") (cons 2 "TRBR") (cons 70 0)))))
    (is (eq :block-record-row clautolisp.autolisp-runtime:*entmake-failure-reason*))
    (is (null (host-entmakex mock (list (cons 0 "BLOCK_RECORD") (cons 2 "TRBR")))))
    (is (eq :missing-group clautolisp.autolisp-runtime:*entmake-failure-reason*))
    (is (null (host-tblsearch mock "BLOCK" "TRBR")))
    (is (same-p before (host-entlast mock)))))

(defun %points-of-curve (curve breaks count)
  "COUNT points in each piece of CURVE, as ELLIPSE-CURVE and SPLINE-CURVE give it."
  (loop for (from to span) in (clautolisp.autolisp-host:curve-pieces breaks)
        append (loop for i to count
                     collect (values (funcall curve (+ from (* (- to from) (/ i count))) span)))))

(test offset-splines-keep-their-distance
  "Every point of the offset of an ellipse or a spline is at the distance from it, and the
curve lies on the side asked for."
  (flet ((worst (kind groups distance)
           (let* ((mock (make-cador))
                  (source (clautolisp.drawing:add-entity
                           (clautolisp.cador::cador-active-drawing mock) groups))
                  (offset (clautolisp.cador::%offset-curve mock source distance)))
             (multiple-value-bind (curve breaks)
                 (if (same-p kind :ellipse)
                     (clautolisp.autolisp-host:ellipse-curve groups)
                     (clautolisp.autolisp-host:spline-curve groups))
               (multiple-value-bind (curve* breaks*) (clautolisp.autolisp-host:spline-curve offset)
                 (let ((points (%points-of-curve curve breaks 2000)))
                   (loop for q in (%points-of-curve curve* breaks* 5)
                         maximize (abs (- (loop for p in points
                                                minimize (sqrt (reduce #'+ (mapcar (lambda (a b) (expt (- a b) 2))
                                                                                   p q))))
                                          (abs distance))))))))))
    (let ((ellipse (list (cons 0 "ELLIPSE") (list 10 1d0 2d0 0d0) (list 11 4d0 0d0 0d0)
                         (list 210 0d0 0d0 1d0) (cons 40 0.5d0) (cons 41 0d0) (cons 42 (* 2 pi))))
          (spline (list* (cons 0 "SPLINE") (cons 70 8) (cons 71 3) (list 210 0d0 0d0 1d0)
                         (append (mapcar (lambda (knot) (cons 40 knot))
                                         '(0d0 0d0 0d0 0d0 1d0 2d0 2d0 2d0 2d0))
                                 '((10 0d0 0d0 0d0) (10 2d0 3d0 0d0) (10 5d0 4d0 0d0)
                                   (10 7d0 1d0 0d0) (10 9d0 2d0 0d0))))))
      (is (< (worst :ellipse ellipse 0.5d0) 1d-3))
      (is (< (worst :ellipse ellipse -0.5d0) 1d-3))
      (is (< (worst :spline spline 0.2d0) 1d-3))
      (is (< (worst :spline spline -0.2d0) 1d-3)))))
