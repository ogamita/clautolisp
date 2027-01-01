(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;; --- Command dispatch (deferred-command-special-form issue) -------
;;;
;;; cador has no command engine: HOST-COMMAND records the routed
;;; token sequence on the per-session command log, echoes one line to
;;; PROMPT-OUTPUT, and returns nil. HOST-COMMAND-LOG reads the log
;;; back oldest-first.

(test host-command-records-tokens-and-returns-nil
  (let ((mock (make-cador)))
    (is (null (clautolisp.autolisp-host:host-command
               mock '("._LINE" "0.0,0.0,0.0" "10.0,10.0,0.0" ""))))
    (is (equal '(("._LINE" "0.0,0.0,0.0" "10.0,10.0,0.0" ""))
               (clautolisp.autolisp-host:host-command-log mock)))))

(test host-command-log-is-oldest-first
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._LINE"))
    (clautolisp.autolisp-host:host-command mock '("._CIRCLE" "1,2" "5.5"))
    (is (equal '(("._LINE") ("._CIRCLE" "1,2" "5.5"))
               (clautolisp.autolisp-host:host-command-log mock)))))

(test host-command-echoes-to-prompt-output
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._LINE" "" "\\"))
    (let ((echo (get-output-stream-string (cador-prompt-output mock))))
      (is (search "Command: ._LINE <RETURN> <PAUSE>" echo)))))

(test host-command-empty-sequence-is-a-cancel
  (let ((mock (make-cador)))
    (is (null (clautolisp.autolisp-host:host-command mock '())))
    (is (equal '(()) (clautolisp.autolisp-host:host-command-log mock)))
    (is (search "Command: *Cancel*"
                (get-output-stream-string (cador-prompt-output mock))))))

;;; --- The drawing-command engine ----------------------------------
;;; (Regression for the SCHMS sigfic fixtures, whose block factories
;;; DRAW through the command channel — ._donut/._line/._text/._solid —
;;; then clone the drawn entities into an entmake BLOCK/ENDBLK pair.)

(defun %ct-types (mock)
  "The group-0 kinds of MOCK's live main-space entities, oldest first."
  (let ((types '()) (e (host-entnext mock nil)))
    (loop while e
          do (push (autolisp-string-value
                    (cdr (assoc 0 (host-entget mock e))))
                   types)
             (setq e (host-entnext mock e)))
    (nreverse types)))

(test command-line-draws-line-entities
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0.0,0.0,0.0" "10.0,10.0,0.0" ""))
    (is (equal '("LINE") (%ct-types mock)))
    ;; Chained points make consecutive segments; Close appends one.
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0,0" "1,0" "1,1" "_c"))
    (is (equal '("LINE" "LINE" "LINE" "LINE") (%ct-types mock)))))

(test command-text-justified-draws-a-text-entity
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._text" "_j" "_tl" "5.0,6.0,0.0" "3.5" "0.0" "NOM DU SIGNAL"))
    (let* ((e (host-entnext mock nil))
           (data (host-entget mock e)))
      (is (string= "TEXT" (autolisp-string-value (cdr (assoc 0 data)))))
      (is (string= "NOM DU SIGNAL"
                   (autolisp-string-value (cdr (assoc 1 data)))))
      (is (= 3.5d0 (cdr (assoc 40 data))))
      ;; _TL -> horizontal left (72=0), vertical top (73=3), aligned
      ;; on group 11.
      (is (eql 0 (cdr (assoc 72 data))))
      (is (eql 3 (cdr (assoc 73 data))))
      (is (consp (cdr (assoc 11 data)))))))

(test command-donut-and-solid-draw-their-entities
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._donut" "0" "2" "1.0,1.0,0.0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._solid" "0,0" "1,0" "0,1" "0,1" ""))
    (is (equal '("LWPOLYLINE" "SOLID") (%ct-types mock)))
    ;; The donut is a closed constant-width two-arc polyline.
    (let* ((e (host-entnext mock nil))
           (data (host-entget mock e)))
      (is (eql 1 (cdr (assoc 70 data))))
      (is (= 1.0d0 (cdr (assoc 43 data)))))))

(test command-unknown-commands-stay-record-only
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._regen"))
    (clautolisp.autolisp-host:host-command
     mock '("._zoom" "_e"))
    (is (null (%ct-types mock)))
    (is (= 2 (length (clautolisp.autolisp-host:host-command-log mock))))))

(test command-drawn-entities-clone-into-a-block-pair
  ;; The schms_creer_bloc shape: draw via commands, walk the new
  ;; entities, entmake BLOCK, clone each with (entmake (entget e)),
  ;; entdel the originals, entmake ENDBLK — then the block holds the
  ;; drawn shapes and model space is clean.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._donut" "0" "2" "0.0,0.0,0.0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0.0,0.0,0.0" "0.0,6.0,0.0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._text" "_j" "_tl" "1.0,9.0,0.0" "3.5" "0.0" "S1"))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0.0,6.0,0.0" "8.0,6.0,0.0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._solid" "8,6" "6,7" "6,5" "6,5" ""))
    (let ((drawn '()) (e (host-entnext mock nil)))
      (loop while e do (push e drawn) (setq e (host-entnext mock e)))
      (setq drawn (nreverse drawn))
      (is (= 5 (length drawn)))
      (host-entmake mock (list (cons 0 "BLOCK") (cons 2 "SIGFIC_CMD")
                               (cons 70 2) (list 10 0.0d0 0.0d0 0.0d0)))
      (dolist (old drawn)
        (host-entmake mock (host-entget mock old)))
      (dolist (old drawn)
        (host-entdel mock old))
      (host-entmake mock (list (cons 0 "ENDBLK")))
      ;; Model space is empty again; the block holds the five clones,
      ;; two of them LINEs — the SCHMS fixture check.
      (is (null (host-entnext mock nil)))
      (let* ((data (host-tblsearch mock "BLOCK" "SIGFIC_CMD"))
             (entry (cdr (assoc -2 data)))
             (types '()))
        (let ((e entry))
          (loop while e
                do (push (autolisp-string-value
                          (cdr (assoc 0 (host-entget mock e))))
                         types)
                   (setq e (host-entnext mock e))))
        (setq types (nreverse types))
        (is (= 5 (length types)))
        (is (= 2 (count "LINE" types :test #'string=)))))))

;;; --- Selection sets through the command channel ------------------
;;; (Regression for the SCHMS "(command \"._erase\" ss \"\")" idiom:
;;; a live selection set is a valid COMMAND argument and the engine
;;; consumes it as object selection.)

(test command-erase-consumes-a-selection-set
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0,0" "1,1" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "2,2" "3,3" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      (is (not (null ss)))
      (clautolisp.autolisp-host:host-command
       mock (list "._erase" ss ""))
      ;; Both lines gone; the database walk is empty.
      (is (null (host-entnext mock nil)))
      (is (null (host-entlast mock))))))

(test command-erase-accepts-the-last-option-and-handles
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0,0" "1,1" ""))
    (clautolisp.autolisp-host:host-command
     mock (list "._erase" "_l" ""))
    (is (null (host-entnext mock nil)))))

(test command-move-translates-the-selection
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0,0" "1,0" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      (clautolisp.autolisp-host:host-command
       mock (list "._move" ss "" "0,0" "10.0,5.0"))
      (let* ((e (host-entnext mock nil))
             (data (host-entget mock e))
             (p10 (cdr (assoc 10 data))))
        (is (= 10.0d0 (first p10)))
        (is (= 5.0d0 (second p10)))))))

(test command-copy-clones-the-selection-displaced
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0,0" "1,0" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      (clautolisp.autolisp-host:host-command
       mock (list "._copy" ss "" "0,0" "5.0,0.0"))
      ;; Two lines now: the original at x=0, the clone at x=5.
      (let ((firsts '()) (e (host-entnext mock nil)))
        (loop while e
              do (push (first (cdr (assoc 10 (host-entget mock e)))) firsts)
                 (setq e (host-entnext mock e)))
        (is (equal '(0.0d0 5.0d0) (sort firsts #'<)))))))

;;; --- The -BLOCK / ROTATE commands (the SCHMS block factory path) --
;;; (schms_creer_bloc: draw via commands, optionally ROTATE the
;;; selection, then "-block" NAME BASE SELECTION "" — the dash form is
;;; the same command with its UI projected on the console TUI.)

(test command-block-registers-and-absorbs-the-selection
  (let ((mock (make-cador)))
    ;; Two lines drawn around (100 50).
    (clautolisp.autolisp-host:host-command
     mock '("._line" "100,50" "100,56" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "100,56" "108,56" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      (clautolisp.autolisp-host:host-command
       mock (list "_.-block" "sigfic_1" "100,50" ss ""))
      ;; The definition exists; model space is empty (the entities
      ;; were absorbed); the block holds the two lines translated so
      ;; the base point is the origin.
      (is (not (null (cador-find-table-record mock :block-record "sigfic_1"))))
      (is (null (host-entnext mock nil)))
      (let* ((data (host-tblsearch mock "BLOCK" "sigfic_1"))
             (entry (cdr (assoc -2 data)))
             (first-data (host-entget mock entry))
             (p10 (cdr (assoc 10 first-data))))
        (is (typep entry 'autolisp-ename))
        (is (= 0.0d0 (first p10)))
        (is (= 0.0d0 (second p10)))
        (let ((second-entity (host-entnext mock entry)))
          (is (typep second-entity 'autolisp-ename))
          (is (null (host-entnext mock second-entity))))))))

(test command-rotate-rotates-the-selection-about-the-base
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "0,0" "1,0" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      ;; Rotate a quarter turn (command input in decimal degrees).
      (clautolisp.autolisp-host:host-command
       mock (list "_.rotate" ss "" "0,0" "90.0"))
      (let* ((e (host-entnext mock nil))
             (data (host-entget mock e))
             (p11 (cdr (assoc 11 data))))
        (is (< (abs (first p11)) 1d-9))
        (is (< (abs (- 1.0d0 (second p11))) 1d-9))))))

(test block-absorption-translates-every-polyline-vertex
  ;; The donut LWPOLYLINE has one 10 group per vertex: -BLOCK's
  ;; translation to the base point must transform them ALL (1.8.19
  ;; regression: only the first was translated, corrupting the
  ;; geometry and the bas/haut discrimination).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._donut" "0" "2" "100.0,50.0,0.0" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      (clautolisp.autolisp-host:host-command
       mock (list "_.-block" "sigfic_d" "100,50" ss "")))
    (let* ((data (host-tblsearch mock "BLOCK" "sigfic_d"))
           (entry (cdr (assoc -2 data)))
           (view (host-entget mock entry))
           (vertices (loop for pair in view
                           when (and (consp pair) (eql 10 (car pair)))
                             collect (cdr pair))))
      (is (= 2 (length vertices)))
      ;; Both vertices are local now: x = ±0.5, y = 0.
      (is (every (lambda (v) (< (abs (second v)) 1d-9)) vertices))
      (is (< (abs (+ 0.5d0 (first (first vertices)))) 1d-9))
      (is (< (abs (- 0.5d0 (first (second vertices)))) 1d-9)))))

(test insert-boundingbox-covers-every-vertex-and-discriminates-side
  ;; A bas-drawn shape (all geometry at or below the insertion point)
  ;; must yield a bounding box that stays below it — the SCHMS côté
  ;; BAS check.
  (let ((mock (make-cador)))
    ;; Donut at the insertion, vertical line going DOWN (côté bas).
    (clautolisp.autolisp-host:host-command
     mock '("._donut" "0" "2" "100.0,50.0,0.0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._line" "100,50" "100,44" ""))
    (let ((ss (host-ssget mock nil :mode "X")))
      (clautolisp.autolisp-host:host-command
       mock (list "_.-block" "sigfic_b" "100,50" ss "")))
    (let* ((doc (%tv-active-document mock))
           (modelspace (host-vlax-get-property mock doc "ModelSpace"))
           (ref (host-vlax-invoke-method
                 mock modelspace "InsertBlock"
                 (list (list 100.0d0 50.0d0 0.0d0) "sigfic_b"
                       1.0d0 1.0d0 1.0d0 0.0d0)))
           (box (host-vlax-invoke-method mock ref "GetBoundingBox" '()))
           (min-corner (first box))
           (max-corner (second box)))
      ;; max-y == the top of the donut's arcs (the products count the
      ;; bulges in a block: probe-bounding-boxes.lsp), min-y == 44 (the line).
      (is (< (abs (- 50.5d0 (second max-corner))) 1d-9))
      (is (< (abs (- 44.0d0 (second min-corner))) 1d-9))
      ;; x spread is the donut's, centred on the insertion.
      (is (< (abs (- 99.5d0 (first min-corner))) 1d-9))
      (is (< (abs (- 100.5d0 (first max-corner))) 1d-9)))))

;;; --- The 14 SCHMS-driven commands (schms-call-inventory §9) -------
;;; ARC / PLINE / MTEXT / WIPEOUT / MIRROR / INSERT / LAYER / LINETYPE
;;; mutate the model; ZOOM / UCS / PEDIT / BREAK / BROWSER / SHELL are
;;; recognised so a driven sequence keeps flowing past them.

(defun %ct-last-data (mock)
  "The entget data of MOCK's most recently created entity."
  (host-entget mock (host-entlast mock)))

(defun %ct-group (data code)
  (cdr (assoc code data)))

(test command-arc-draws-an-arc-through-three-points
  (let ((mock (make-cador)))
    ;; (1,0) (0,1) (-1,0): the unit circle centred at the origin.
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "1,0" "0,1" "-1,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (string= "ARC" (autolisp-string-value (%ct-group data 0))))
      (is (< (abs (- 1.0d0 (%ct-group data 40))) 1d-6))       ; radius
      (let ((center (%ct-group data 10)))
        (is (< (abs (first center)) 1d-6))
        (is (< (abs (second center)) 1d-6)))
      (is (< (abs (- 0.0d0 (%ct-group data 50))) 1d-6))        ; start angle
      (is (< (abs (- pi (%ct-group data 51))) 1d-6)))))        ; end angle

(test command-arc-angles-are-radians-in-0-2pi
  ;; cador-curve-length-and-sampling: entget reports an ARC's 50/51 in
  ;; [0, 2pi); the 3-point form used to store atan's negative angles.
  (let ((mock (make-cador)))
    ;; (0,-1) (1,0) (0,1): the right half circle, 270 -> 90 degrees.
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "0,-1" "1,0" "0,1" ""))
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- (* 1.5d0 pi) (%ct-group data 50))) 1d-6))
      (is (< (abs (- (* 0.5d0 pi) (%ct-group data 51))) 1d-6)))))

(test command-arc-center-forms
  (let ((mock (make-cador)))
    ;; C center start end: the end point fixes the end angle only
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "_c" "0,0" "10,0" "0,20"))
    (let ((data (%ct-last-data mock)))
      (is (string= "ARC" (autolisp-string-value (%ct-group data 0))))
      (is (< (abs (- 10.0d0 (%ct-group data 40))) 1d-9))
      (is (< (abs (%ct-group data 50)) 1d-9))
      (is (< (abs (- (* 0.5d0 pi) (%ct-group data 51))) 1d-9)))
    ;; start C center Angle -90: clockwise, i.e. CCW from 270 to 0 degrees
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "_c" "0,0" "_a" "-90"))
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- (* 1.5d0 pi) (%ct-group data 50))) 1d-9))
      (is (< (abs (%ct-group data 51)) 1d-9)))))

(test command-pline-draws-a-closed-lwpolyline
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._pline" "0,0" "1,0" "1,1" "_c"))
    (let ((data (%ct-last-data mock)))
      (is (string= "LWPOLYLINE" (autolisp-string-value (%ct-group data 0))))
      (is (= 3 (%ct-group data 90)))                           ; vertex count
      (is (= 1 (%ct-group data 70)))                           ; closed
      (is (= 3 (count 10 data :key #'car))))))                 ; one 10 per vertex

(test command-mtext-draws-an-mtext
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._mtext" "0,0" "10,5" "Hello" ""))
    (let ((data (%ct-last-data mock)))
      (is (string= "MTEXT" (autolisp-string-value (%ct-group data 0))))
      (is (string= "Hello" (autolisp-string-value (%ct-group data 1))))
      (is (< (abs (- 10.0d0 (%ct-group data 41))) 1d-9)))))    ; reference width

(test command-wipeout-draws-a-wipeout
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._wipeout" "0,0" "2,0" "2,2" "0,2" ""))
    (let ((data (%ct-last-data mock)))
      (is (string= "WIPEOUT" (autolisp-string-value (%ct-group data 0))))
      (is (equal '(0.0d0 0.0d0 0.0d0) (%ct-group data 10)))
      (is (equal '(2.0d0 0.0d0 0.0d0) (%ct-group data 11)))
      (is (= 5 (%ct-group data 91))))))

(test command-mirror-reflects-and-keeps-the-source
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "1,2" ""))
    ;; Mirror the last entity across the Y axis, keeping the original.
    (clautolisp.autolisp-host:host-command
     mock '("._mirror" "_l" "" "0,0" "0,1" "_n"))
    (is (equal '("LINE" "LINE") (%ct-types mock)))
    ;; The clone (entlast) sits at x = -1.
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- -1.0d0 (first (%ct-group data 10)))) 1d-6))
      (is (< (abs (- -1.0d0 (first (%ct-group data 11)))) 1d-6)))))

(test command-mirror-yes-erases-the-source
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "1,2" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._mirror" "_l" "" "0,0" "0,1" "_y"))
    ;; Original erased, only the reflected clone remains.
    (is (equal '("LINE") (%ct-types mock)))
    (is (< (abs (- -1.0d0 (first (%ct-group (%ct-last-data mock) 10)))) 1d-6))))

(test command-insert-creates-a-block-reference
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._insert" "MYBLK" "5,5" "2" "3" "0" ""))
    (let ((data (%ct-last-data mock)))
      (is (string= "INSERT" (autolisp-string-value (%ct-group data 0))))
      (is (string= "MYBLK" (autolisp-string-value (%ct-group data 2))))
      (let ((p (%ct-group data 10)))
        (is (and (< (abs (- 5.0d0 (first p))) 1d-9)
                 (< (abs (- 5.0d0 (second p))) 1d-9))))
      (is (< (abs (- 2.0d0 (%ct-group data 41))) 1d-9))        ; xscale
      (is (< (abs (- 3.0d0 (%ct-group data 42))) 1d-9))        ; yscale
      ;; no attributes, no 66 (probe-ucs-command-2.lsp, the three products)
      (is (null (%ct-group data 66))))))

(test command-insert-consumes-attribute-values-and-keeps-flowing
  ;; Attribute values are swallowed (not modelled — schms §9), and a command
  ;; that follows them still runs.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._insert" "BLK" "0,0" "1" "1" "0" "V1" "V2" "" "._circle" "9,9" "1"))
    (is (equal '("INSERT" "CIRCLE") (%ct-types mock)))))

(test command-layer-make-creates-and-sets-current
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_m" "MURS" ""))
    (is (not (null (cador-find-table-record mock :layer "MURS"))))
    (is (string= "MURS" (sysvar-cell-value (cador-sysvar mock "CLAYER"))))
    ;; A subsequent LINE lands on the new current layer.
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (is (string= "MURS" (autolisp-string-value
                         (%ct-group (%ct-last-data mock) 8))))))

(test command-layer-new-accepts-a-comma-list
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_n" "A,B,C" ""))
    (is (not (null (cador-find-table-record mock :layer "A"))))
    (is (not (null (cador-find-table-record mock :layer "B"))))
    (is (not (null (cador-find-table-record mock :layer "C"))))))

(test command-linetype-load-registers-an-ltype
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._linetype" "_l" "DASHED" "acad.lin" ""))
    (is (not (null (cador-find-table-record mock :ltype "DASHED"))))))

(test command-recognised-noop-keeps-the-sequence-flowing
  ;; The key dispatch fix: a recognised no-op in the MIDDLE of a driven
  ;; sequence must not stop the commands that follow it.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._zoom" "_e" "._line" "0,0" "1,1" "" "._ucs" "_w" "._circle" "5,5" "2"))
    (is (equal '("LINE" "CIRCLE") (%ct-types mock)))))

;;; --- alref Phase 4 S1: draw constructions, measured on the vendors ----
;;;
;;; Expected values are probes/sources/probe-commands.lsp's BricsCAD V26
;;; results (20261003T151707Z); the geometry is what the vendor made.

(defun %ct-run (tokens)
  "A fresh host after one (command . TOKENS); returns it."
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock tokens)
    mock))

(defun %ct-near (a b)
  (if (consp a)
      (every (lambda (x y) (< (abs (- x y)) 1d-5)) a b)
      (< (abs (- a b)) 1d-5)))

(defun %ct-vertices (data)
  (loop for (code . value) in data when (eql code 10) collect value))

(test command-point-ray-xline-as-measured
  (let ((d (%ct-last-data (%ct-run '("_.POINT" "1,2")))))
    (is (string= "POINT" (autolisp-string-value (%ct-group d 0))))
    (is (%ct-near '(1 2 0) (%ct-group d 10))))
  (let ((d (%ct-last-data (%ct-run '("_.RAY" "0,0" "1,1" "")))))
    (is (string= "RAY" (autolisp-string-value (%ct-group d 0))))
    (is (%ct-near '(0.707107 0.707107 0) (%ct-group d 11))))
  (let ((d (%ct-last-data (%ct-run '("_.XLINE" "0,0" "1,2" "")))))
    (is (string= "XLINE" (autolisp-string-value (%ct-group d 0))))
    (is (%ct-near '(0.447214 0.894427 0) (%ct-group d 11)))))

(test command-ellipse-both-forms-as-measured
  (let ((d (%ct-last-data (%ct-run '("_.ELLIPSE" "0,0" "4,0" "1")))))
    (is (%ct-near '(2 0 0) (%ct-group d 10)))
    (is (%ct-near '(-2 0 0) (%ct-group d 11)))
    (is (%ct-near 0.5 (%ct-group d 40))))
  (let ((d (%ct-last-data (%ct-run '("_.ELLIPSE" "_C" "0,0" "4,0" "1")))))
    (is (%ct-near '(0 0 0) (%ct-group d 10)))
    (is (%ct-near '(4 0 0) (%ct-group d 11)))
    (is (%ct-near 0.25 (%ct-group d 40)))))

(test command-polygon-and-rectang-vertex-order-as-measured
  (flet ((verts (tokens) (%ct-vertices (%ct-last-data (%ct-run tokens)))))
    (let ((v (verts '("_.POLYGON" "6" "0,0" "_I" "2"))))
      (is (= 6 (length v)))
      (is (%ct-near '(-1 1.732051) (first v)))
      (is (%ct-near '(1 1.732051) (sixth v))))
    (let ((v (verts '("_.POLYGON" "5" "0,0" "_C" "2"))))
      (is (%ct-near '(0 2.472136) (first v)))
      (is (%ct-near '(-1.453085 -2) (third v))))
    (is (every #'%ct-near '((0 0) (2 0) (2 2) (0 2))
               (verts '("_.POLYGON" "4" "_E" "0,0" "2,0"))))
    (is (every #'%ct-near '((3 2) (0 2) (0 0) (3 0))
               (verts '("_.RECTANG" "3,2" "0,0"))))))

(test command-3dpoly-makes-a-3d-polyline-run
  (let ((mock (%ct-run '("_.3DPOLY" "0,0,0" "1,0,1" "1,1,2" ""))))
    (is (equal '("POLYLINE" "VERTEX" "VERTEX" "VERTEX" "SEQEND") (%ct-types mock)))
    (is (eql 8 (%ct-group (%ct-last-data mock) 70)))))

(test command-headless-noops-are-recognised
  ;; Recognised (a following command in the same call still runs).
  (let ((mock (%ct-run '("_.PROPERTIES" "" "_.POINT" "5,5"))))
    (is (equal '("POINT") (%ct-types mock)))))

(test command-spline-is-the-natural-chord-length-cubic-as-measured
  ;; BricsCAD: knots 0 0 0 0 1.414214 2.828427 4.242641 x4, control points
  ;; (0,0) (0.333333,0.555556) (1,1.666667) (2,-0.666667) (2.666667,0.444444) (3,1).
  (let* ((d (%ct-last-data (%ct-run '("_.SPLINE" "0,0" "1,1" "2,0" "3,1" "" "" ""))))
         (knots (loop for (c . v) in d when (eql c 40) collect v))
         (ctrl (%ct-vertices d)))
    (is (eql 1064 (%ct-group d 70)))
    (is (= 10 (length knots)))
    (is (%ct-near 1.414214 (fifth knots)))
    (is (= 6 (length ctrl)))
    (is (%ct-near '(0.333333 0.555556 0) (second ctrl)))
    (is (%ct-near '(2 -0.666667 0) (fourth ctrl)))))

(test command-mline-records-vertices-miters-and-element-distances
  (let ((mock (make-cador)))
    (host-setvar mock "CMLSCALE" 20.0d0)
    (clautolisp.autolisp-host:host-command mock '("_.MLINE" "0,0" "4,0" "4,3" ""))
    (let* ((d (%ct-last-data mock))
           (distances (loop for (c . v) in d when (eql c 41) collect v)))
      (is (eql 3 (%ct-group d 72)))
      (is (%ct-near 20.0 (%ct-group d 40)))
      ;; per vertex: element 1 (0, 0), element 2 (-20 | -28.28 at the corner, 0)
      (is (%ct-near -20.0 (nth 2 distances)))
      (is (%ct-near -28.284271 (nth 6 distances))))))

(test fresh-drawing-holds-the-template-values
  ;; Not the catalogue's zero stand-ins (sysvar-template-defaults-undocumented):
  ;; acad.dwt's values under en_US, acadiso.dwt's elsewhere (AutoCAD 2026
  ;; "Initial value: X (imperial) or Y (metric)"; BricsCAD's for its own cells).
  (let ((saved (mapcar (lambda (v) (cons v (uiop:getenv v))) '("LC_ALL" "LC_NUMERIC" "LANG"))))
    (flet ((fresh (lang)
             (setf (uiop:getenv "LC_ALL") "" (uiop:getenv "LC_NUMERIC") ""
                   (uiop:getenv "LANG") lang)
             (make-cador)))
      (unwind-protect
           (let ((imperial (fresh "en_US.UTF-8"))
                 (metric (fresh "fr_FR.UTF-8")))
             (is (%ct-near 0.18 (host-getvar imperial "DIMASZ")))
             (is (equal '(12.0d0 9.0d0) (host-getvar imperial "LIMMAX")))
             (is (%ct-near 1.0 (host-getvar imperial "CMLSCALE")))
             (is (string= "Standard" (autolisp-string-value (host-getvar imperial "DIMSTYLE"))))
             (is (string= "." (autolisp-string-value (host-getvar imperial "DIMDSEP"))))
             (is (eql 1 (host-getvar imperial "INSUNITS")))
             (is (%ct-near 2.5 (host-getvar metric "DIMASZ")))
             (is (equal '(420.0d0 297.0d0) (host-getvar metric "LIMMAX")))
             (is (%ct-near 20.0 (host-getvar metric "CMLSCALE")))
             (is (string= "ISO-25" (autolisp-string-value (host-getvar metric "DIMSTYLE"))))
             (is (string= "," (autolisp-string-value (host-getvar metric "DIMDSEP"))))
             (is (string= "ANGLE" (autolisp-string-value (host-getvar metric "HPNAME"))))
             (is (eql 4 (host-getvar metric "INSUNITS")))
             (is (eql 1 (host-getvar metric "MEASUREMENT")))
             ;; The current dimension style is a record of the DIMSTYLE table.
             (is (gethash "ISO-25" (gethash :dimstyle (clautolisp.cador::cador-tables metric))))
             ;; It has the sizes, which the DXF file takes from there.
             (let ((record (symbol-table-record-data
                            (gethash "ISO-25" (gethash :dimstyle (clautolisp.cador::cador-tables metric))))))
               (loop for (code . value) in '((41 . 2.5) (44 . 1.25) (140 . 2.5) (147 . 0.625))
                     do (is (%ct-near value (or (cdr (assoc code record)) 0))))))
        (loop for (var . value) in saved
              do (setf (uiop:getenv var) (or value "")))))))

(test fresh-drawing-measurement-follows-the-locale
  ;; pjb 2026-10-04: imperial (0) under en_US, metric (1) otherwise; the
  ;; first non-empty of LC_ALL, LC_NUMERIC, LANG decides.
  (let ((saved (mapcar (lambda (v) (cons v (uiop:getenv v))) '("LC_ALL" "LC_NUMERIC" "LANG"))))
    (flet ((with-locale (all numeric lang)
             (setf (uiop:getenv "LC_ALL") (or all "")
                   (uiop:getenv "LC_NUMERIC") (or numeric "")
                   (uiop:getenv "LANG") (or lang ""))
             (let ((mock (make-cador)))
               (list (host-getvar mock "MEASUREMENT") (host-getvar mock "MEASUREINIT")))))
      (unwind-protect
           (progn
             (is (equal '(0 0) (with-locale nil nil "en_US.UTF-8")))
             (is (equal '(1 1) (with-locale nil nil "fr_FR.UTF-8")))
             (is (equal '(1 1) (with-locale nil "de_DE" "en_US.UTF-8")))
             (is (equal '(0 0) (with-locale "en_US" "de_DE" "fr_FR")))
             (is (equal '(1 1) (with-locale nil nil "en_GB.UTF-8")))
             (is (equal '(1 1) (with-locale nil nil nil))))
        (loop for (var . value) in saved
              do (setf (uiop:getenv var) (or value "")))))))

;;; --- alref Phase 4 S2: selection by window, crossing and point --------

(test command-selection-window-crossing-and-point
  (flet ((erased-after (selection)
           ;; Draw a line inside (1,1)-(2,2) and one crossing x = 3, then
           ;; ERASE with SELECTION; return what is left.
           (let ((mock (make-cador)))
             (clautolisp.autolisp-host:host-command
              mock (append '("_.LINE" "1,1" "2,2" "" "_.LINE" "0,5" "6,5" ""
                             "_.ERASE")
                           selection '("")))
             (%ct-types mock))))
    ;; Window 0,0 - 4,6: the first line is inside, the second crosses out.
    (is (equal '("LINE") (erased-after '("_W" "0,0" "4,6"))))
    ;; Crossing: both.
    (is (equal '() (erased-after '("_C" "0,0" "4,6"))))
    ;; A point ON the second line picks it alone.
    (is (equal '("LINE") (erased-after '("3,5"))))
    ;; A point on nothing ends the selection; nothing is erased.
    (is (equal '("LINE" "LINE") (erased-after '("9,9"))))))

;;; --- alref Phase 4 S2: modify / property commands, as measured --------
;;; AutoCAD 2022 (job 16914186872) and BricsCAD V26 (job 16914186873).

(test command-scale-align-change-as-measured
  (let ((d (%ct-last-data (%ct-run '("_.CIRCLE" "1,0" "1" "_.SCALE" "_L" "" "0,0" "2")))))
    (is (%ct-near '(2 0 0) (%ct-group d 10)))
    (is (%ct-near 2.0 (%ct-group d 40))))
  (let ((d (%ct-last-data (%ct-run '("_.LINE" "0,0" "2,0" ""
                                     "_.ALIGN" "_L" "" "0,0" "1,1" "2,0" "1,3" "" "_N")))))
    (is (%ct-near '(1 1 0) (%ct-group d 10)))
    (is (%ct-near '(1 3 0) (%ct-group d 11))))
  (let ((d (%ct-last-data (%ct-run '("_.LINE" "0,0" "2,0" "" "_.CHANGE" "_L" "" "3,3")))))
    (is (%ct-near '(0 0 0) (%ct-group d 10)))
    (is (%ct-near '(3 3 0) (%ct-group d 11)))))

(test command-chprop-matchprop-setbylayer-colour
  (let ((d (%ct-last-data (%ct-run '("_.CIRCLE" "0,0" "1" "_.CHPROP" "_L" "" "_C" "1" "")))))
    (is (eql 1 (%ct-group d 62)))
    ;; The vendors list colour right after the layer.
    (is (eql 62 (car (nth (1+ (position 8 d :key #'car)) d)))))
  (let ((mock (%ct-run '("_.CIRCLE" "0,0" "1" "_.CHPROP" "_L" "" "_C" "3" ""
                         "_.LINE" "5,5" "6,6" "" "_.MATCHPROP" "0.7071,0.7071" "5.5,5.5" ""))))
    (is (eql 3 (%ct-group (%ct-last-data mock) 62))))
  (let ((d (%ct-last-data (%ct-run '("_.CIRCLE" "0,0" "1" "_.CHPROP" "_L" "" "_C" "2" ""
                                     "_.SETBYLAYER" "_L" "" "_Y" "_Y")))))
    (is (null (assoc 62 d)))))

(test command-explode-stretch-lengthen-convertpoly
  (is (equal '("LINE" "LINE" "LINE" "LINE")
             (%ct-types (%ct-run '("_.RECTANG" "0,0" "2,1" "_.EXPLODE" "_L" "")))))
  (let ((d (%ct-last-data (%ct-run '("_.LINE" "0,0" "4,0" ""
                                     "_.STRETCH" "_C" "3,-1" "5,1" "" "4,0" "6,1")))))
    (is (%ct-near '(0 0 0) (%ct-group d 10)))
    (is (%ct-near '(6 1 0) (%ct-group d 11))))
  (let ((d (%ct-last-data (%ct-run '("_.LINE" "0,0" "4,0" "" "_.LENGTHEN" "_DE" "1" "4,0" "")))))
    (is (%ct-near '(5 0 0) (%ct-group d 11))))
  (is (equal '("POLYLINE" "VERTEX" "VERTEX" "VERTEX" "SEQEND")
             (%ct-types (%ct-run '("_.PLINE" "0,0" "2,0" "2,1" ""
                                   "_.CONVERTPOLY" "_H" "_L" ""))))))

;;; --- alref Phase 4 S3: NEW, OPEN, MENULOAD ---------------------------

(test command-new-open-and-menuload-notify-the-ui
  ;; A uniquely named menu file, removed afterwards: a fixed
  ;; /tmp/cador-menuload-test.mnu left by one user's run was refused to every
  ;; other user's (the sticky /tmp: "Permission denied").
  (uiop:with-temporary-file (:pathname menu :prefix "cador-menuload-test"
                             :type "mnu" :keep nil)
    (let ((events '()) (mock (make-cador)))
      (with-open-file (out menu :direction :output :if-exists :supersede)
        (write-string "(:band \"Draw\" (:button \"Line\" :action \"LINE\"))
(:menu-bar (:menu \"File\" (:item \"New\" :action \"NEW\")))
(not-a-ui-form)" out))
      (let ((clautolisp.cador:*cador-command-ui-hook*
              (lambda (host event &rest args)
                (declare (ignore host))
                (push (cons event args) events))))
        ;; NEW: a second document, current.
        (clautolisp.autolisp-host:host-command mock '("_.NEW" "."))
        (is (= 2 (length (clautolisp.autolisp-host:host-document-list mock))))
        (is (equal (clautolisp.autolisp-host:host-current-document mock)
                   (second (first events))))
        ;; OPEN a real drawing: the bundled empty-drawing template (DXF).
        (clautolisp.autolisp-host:host-command
         mock (list "_.OPEN" (namestring (clautolisp.drawing:drawing-template-path))))
        (is (= 3 (length (clautolisp.autolisp-host:host-document-list mock))))
        ;; :DOCUMENT-OPENED, then the switch's :DOCUMENT-ACTIVATED.
        (is (member :document-opened (mapcar #'car (subseq events 0 2))))
        ;; MENULOAD: only the UI forms reach the UI.
        (clautolisp.autolisp-host:host-command mock (list "_.MENULOAD" (namestring menu)))
        (destructuring-bind (event forms path) (first events)
          (is (eq :menu-loaded event))
          (is (equal '(:band :menu-bar) (mapcar #'first forms)))
          (is (string= (namestring menu) path)))))))

;;; --- alref Phase 4 S5: geometry editing ------------------------------

(defun %ct-lines (mock)
  "The (start end) 2D pairs of MOCK's live LINEs, oldest first, rounded."
  (let ((out '()) (e (host-entnext mock nil)))
    (loop while e
          do (let ((d (host-entget mock e)))
               (when (string= "LINE" (autolisp-string-value (cdr (assoc 0 d))))
                 (push (mapcar (lambda (p) (mapcar (lambda (x) (/ (round (* 1000 x)) 1000))
                                                   (list (first p) (second p))))
                               (list (cdr (assoc 10 d)) (cdr (assoc 11 d))))
                       out)))
             (setq e (host-entnext mock e)))
    (nreverse out)))

(defun %ct-two-lines (a1 a2 b1 b2)
  "A host with LINE A then LINE B; returns (values HOST A-ENAME B-ENAME)."
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock (list "_.LINE" a1 a2 ""))
    (let ((a (host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock (list "_.LINE" b1 b2 ""))
      (values mock a (host-entlast mock)))))

(test command-trim-and-extend-both-modes
  ;; Classic (TRIMEXTENDMODE 0): edge, RETURN, then the pick.
  (multiple-value-bind (mock a edge) (%ct-two-lines "0,0" "4,0" "2,-1" "2,1")
    (host-setvar mock "TRIMEXTENDMODE" 0)
    (clautolisp.autolisp-host:host-command
     mock (list "_.TRIM" edge "" (list a '(3.0d0 0.0d0 0.0d0)) ""))
    (is (equal '(((0 0) (2 0)) ((2 -1) (2 1))) (%ct-lines mock))))
  ;; Quick (TRIMEXTENDMODE 1, the default): every object is an edge.
  (multiple-value-bind (mock a) (%ct-two-lines "0,0" "4,0" "2,-1" "2,1")
    (host-setvar mock "TRIMEXTENDMODE" 1)
    (clautolisp.autolisp-host:host-command mock (list "_.TRIM" (list a '(1.0d0 0.0d0 0.0d0)) ""))
    (is (equal '((2 0) (4 0)) (first (%ct-lines mock)))))
  (multiple-value-bind (mock a edge) (%ct-two-lines "0,0" "1,0" "3,-1" "3,1")
    (host-setvar mock "TRIMEXTENDMODE" 0)
    (clautolisp.autolisp-host:host-command
     mock (list "_.EXTEND" edge "" (list a '(1.0d0 0.0d0 0.0d0)) ""))
    (is (equal '((0 0) (3 0)) (first (%ct-lines mock))))))

(test command-fillet-chamfer-offset-break-pedit-overkill
  (multiple-value-bind (mock a b) (%ct-two-lines "0,0" "4,0" "4,0" "4,4")
    (clautolisp.autolisp-host:host-command mock '("_.FILLET" "_R" "1"))
    (clautolisp.autolisp-host:host-command
     mock (list "_.FILLET" (list a '(2.0d0 0.0d0 0.0d0)) (list b '(4.0d0 2.0d0 0.0d0))))
    (is (equal '(((0 0) (3 0)) ((4 1) (4 4))) (%ct-lines mock)))
    (let ((arc (%ct-last-data mock)))
      (is (%ct-near '(3 1 0) (%ct-group arc 10)))
      (is (%ct-near 1.0 (%ct-group arc 40)))))
  (multiple-value-bind (mock a b) (%ct-two-lines "0,0" "4,0" "4,0" "4,4")
    (clautolisp.autolisp-host:host-command mock '("_.CHAMFER" "_D" "1" "1"))
    (clautolisp.autolisp-host:host-command
     mock (list "_.CHAMFER" (list a '(2.0d0 0.0d0 0.0d0)) (list b '(4.0d0 2.0d0 0.0d0))))
    (is (equal '(((0 0) (3 0)) ((4 1) (4 4)) ((3 0) (4 1))) (%ct-lines mock))))
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.LINE" "0,0" "4,0" ""))
    (clautolisp.autolisp-host:host-command
     mock (list "_.OFFSET" "1" (list (host-entlast mock) '(2.0d0 0.0d0 0.0d0)) "2,1" ""))
    (is (equal '(((0 0) (4 0)) ((0 1) (4 1))) (%ct-lines mock))))
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.LINE" "0,0" "4,0" ""))
    (clautolisp.autolisp-host:host-command
     mock (list "_.BREAK" (list (host-entlast mock) '(1.0d0 0.0d0 0.0d0)) "3,0"))
    (is (equal '(((0 0) (1 0)) ((3 0) (4 0))) (%ct-lines mock))))
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.LINE" "0,0" "4,0" ""))
    (clautolisp.autolisp-host:host-command
     mock (list "_.PEDIT" (list (host-entlast mock) '(2.0d0 0.0d0 0.0d0)) "_Y" "_W" "0.5" ""))
    (let ((d (%ct-last-data mock)))
      (is (string= "LWPOLYLINE" (autolisp-string-value (%ct-group d 0))))
      (is (%ct-near 0.5 (%ct-group d 43)))))
  (multiple-value-bind (mock a b) (%ct-two-lines "0,0" "4,0" "0,0" "4,0")
    (clautolisp.autolisp-host:host-command mock (list "_.-OVERKILL" a b "" ""))
    (is (= 1 (length (%ct-lines mock))))))

;;; --- cador-4 slice 4: a declined command leaves a notice ---------------------

(test unknown-command-leaves-a-console-notice
  (let ((host (make-cador)))
    (clautolisp.autolisp-host:host-command host '("_.NOSUCHCMD" "1,1" "_.LINE" "0,0" "1,1" ""))
    (let ((console (get-output-stream-string (cador-prompt-output host))))
      (is (search "; cador: unknown command NOSUCHCMD -- the rest of the command sequence is ignored."
                  console)))
    ;; Interpretation stopped at it: the LINE after it was not drawn.
    (is (null (clautolisp.autolisp-host:host-entlast host)))))

(test failing-command-leaves-a-console-notice
  (let ((host (make-cador)))
    (setf (gethash "PRBFAIL" clautolisp.cador::*cador-commands*)
          (lambda (host tokens) (declare (ignore host tokens)) (error "probe failure")))
    (unwind-protect
         (progn
           (clautolisp.autolisp-host:host-command host '("_.PRBFAIL"))
           (is (search "; cador: PRBFAIL failed: probe failure"
                       (get-output-stream-string (cador-prompt-output host))))
           ;; CMDECHO 0 silences the notice, as it does the echo.
           (clautolisp.autolisp-host:host-setvar host "CMDECHO" 0)
           (clautolisp.autolisp-host:host-command host '("_.PRBFAIL"))
           (is (string= "" (get-output-stream-string (cador-prompt-output host)))))
      (remhash "PRBFAIL" clautolisp.cador::*cador-commands*))))

;;; --- alref final round: LOAD (a shape file) and SHAPE --------------------------

(test shape-after-load-makes-the-measured-entity
  (let* ((host (make-cador))
         (dir (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "cador-shape-~D/" (random 1000000))
                                (uiop:temporary-directory))))
         (shx (merge-pathnames "probeshp.shx" dir)))
    (ensure-directories-exist dir)
    (unwind-protect
         (progn
           (with-open-file (out shx :direction :output :if-exists :supersede)
             (write-string "*1,1,TRACK1" out))
           ;; No shape file loaded: SHAPE makes nothing.
           (clautolisp.autolisp-host:host-command host '("_.SHAPE" "TRACK1" "0,0" "1" "0"))
           (is (null (clautolisp.autolisp-host:host-entlast host)))
           (clautolisp.autolisp-host:host-command host (list "_.LOAD" (namestring shx)))
           (clautolisp.autolisp-host:host-command host '("_.SHAPE" "TRACK1" "0,0" "1" "0"))
           (let ((data (clautolisp.autolisp-host:host-entget
                        host (clautolisp.autolisp-host:host-entlast host))))
             (flet ((g (code)
                      (let ((v (cdr (assoc code data))))
                        (if (typep v 'clautolisp.autolisp-runtime:autolisp-string)
                            (clautolisp.autolisp-runtime:autolisp-string-value v)
                            v))))
               (is (equal "SHAPE" (g 0)))
               (is (equal "0" (g 8)))
               (is (equal '(0d0 0d0 0d0) (g 10)))
               (is (= 1 (g 40)))
               (is (equal "TRACK1" (g 2)))
               (is (= 0 (g 50)))
               (is (= 1 (g 41)))
               (is (= 0 (g 51))))))
      (uiop:delete-directory-tree dir :validate t :if-does-not-exist :ignore))))


;;; Keyboard aliases and local command names as COMMAND's command name
;;; (deferred-aliases-more-locales item 3). Measured on BricsCAD V27.1.07
;;; en_US and V27.1.05 fr_FR (2026-12-13): (command "L" ...), "_L", "._L",
;;; "C", "REC" draw; so do COMMAND-S and VL-CMDF; "LIGNE" draws under fr_FR.

(defmacro %ct-with-locale ((locale) &body body)
  (let ((saved (gensym "SAVED")))
    `(let ((,saved (mapcar (lambda (v) (cons v (uiop:getenv v)))
                           '("LC_ALL" "LC_MESSAGES" "LANG"))))
       (unwind-protect
            (progn (setf (uiop:getenv "LC_ALL") ,locale
                         (uiop:getenv "LC_MESSAGES") ""
                         (uiop:getenv "LANG") ,locale)
                   ,@body)
         (loop for (var . value) in ,saved
               do (setf (uiop:getenv var) (or value "")))))))

(defun %ct-aliased (aliases tokens)
  "The entity kinds one (command . TOKENS) draws on a host whose session
aliases are ALIASES."
  (let ((mock (make-cador)))
    (setf (clautolisp.autolisp-host:host-command-aliases mock) aliases)
    (clautolisp.autolisp-host:host-command mock tokens)
    (%ct-types mock)))

(test command-accepts-a-keyboard-alias
  (%ct-with-locale ("en_US.UTF-8")
  (let ((aliases '(("L" . "LINE") ("C" . "CIRCLE") ("-LA" . "-LAYER"))))
    (dolist (name '("L" "l" "_L" "._L" "_.L"))
      (is (equal '("LINE") (%ct-aliased aliases (list name "0,0" "10,0" "")))
          "~S" name))
    (is (equal '("CIRCLE") (%ct-aliased aliases '("C" "5,5" "2"))))
    ;; a name that is neither a command nor an alias stays unknown
    (is (null (%ct-aliased aliases '("ZZQ" "0,0" "10,0" ""))))
    ;; a command wins over an alias of the same name
    (is (equal '("LINE") (%ct-aliased '(("LINE" . "CIRCLE")) '("LINE" "0,0" "10,0" "")))))))

(test command-accepts-a-local-alias-and-a-local-command-name
  (%ct-with-locale ("fr_FR.UTF-8")
    ;; the French alias L stands for the local LIGNE, which is _LINE
    (is (equal '("LINE") (%ct-aliased '(("L" . "LIGNE")) '("L" "0,0" "10,0" ""))))
    (is (equal '("LINE") (%ct-aliased '(("L" . "LIGNE")) '("_L" "0,0" "10,0" ""))))
    ;; the local command name itself
    (is (equal '("LINE") (%ct-aliased '() '("LIGNE" "0,0" "10,0" ""))))
    (is (equal '("CIRCLE") (%ct-aliased '() '("CERCLE" "5,5" "2"))))))

(test command-refuses-a-bare-international-name-under-a-local-locale
  ;; BricsCAD V27.1.05 fr_FR: (command "LINE" ...) draws nothing,
  ;; "_LINE" and "LIGNE" draw; V27.1.07 en_US: "LINE" draws.
  (%ct-with-locale ("fr_FR.UTF-8")
    (is (null (%ct-aliased '() '("LINE" "0,0" "10,0" ""))))
    (is (null (%ct-aliased '() '("line" "0,0" "10,0" ""))))
    (is (null (%ct-aliased '() '("CIRCLE" "5,5" "2"))))
    (is (equal '("LINE") (%ct-aliased '() '("_LINE" "0,0" "10,0" ""))))
    (is (equal '("LINE") (%ct-aliased '() '("._LINE" "0,0" "10,0" ""))))
    (is (equal '("CIRCLE") (%ct-aliased '() '("_CIRCLE" "5,5" "2"))))
    ;; a command named alike in both languages stays accepted bare
    (is (null (clautolisp.cador::%bare-international-name (make-cador) "ZOOM")))
    (is (equal "LIGNE" (clautolisp.cador::%bare-international-name (make-cador) "LINE"))))
  (%ct-with-locale ("en_US.UTF-8")
    (is (equal '("LINE") (%ct-aliased '() '("LINE" "0,0" "10,0" ""))))
    (is (equal '("CIRCLE") (%ct-aliased '() '("CIRCLE" "5,5" "2"))))))

(test dimension-styles-of-a-new-metric-drawing
  ;; AutoCAD 2022 has Standard beside ISO-25, BricsCAD V25 and V27 only ISO-25:
  ;; probes/sunset/probe-dimension-style-records.lsp
  (%ct-with-locale ("fr_FR.UTF-8")
    (let ((session (clautolisp.autolisp-runtime:evaluation-context-session
                    (clautolisp.autolisp-runtime:current-evaluation-context))))
      (unwind-protect
           (loop for (dialect . styles) in '((:autocad-2022 "ISO-25" "Standard") (:bricscad-v27 "ISO-25"))
                 do (clautolisp.autolisp-runtime:set-runtime-session-dialect
                     session (clautolisp.autolisp-reader:find-autolisp-dialect dialect))
                    (is (equal styles
                               (sort (loop for name being the hash-keys
                                             of (gethash :dimstyle (clautolisp.cador::cador-tables (make-cador)))
                                           collect name)
                                     #'string<))
                        "~A" dialect))
        (clautolisp.autolisp-runtime:set-runtime-session-dialect
         session (clautolisp.autolisp-reader:autolisp-dialect-clautolisp))))))

(test command-takes-no-keyboard-alias-under-autocad
  ;; GUI AutoCAD 2022 fr, its acad.pgp loaded (al-gui / al3 probes,
  ;; 2026-12-21): COMMAND of "L", "_L", "C", "REC" draws nothing, of the local
  ;; and international names it draws. BricsCAD V27 resolves the aliases.
  (%ct-with-locale ("en_US.UTF-8")
    (let ((session (clautolisp.autolisp-runtime:evaluation-context-session
                    (clautolisp.autolisp-runtime:current-evaluation-context)))
          (aliases '(("L" . "LINE") ("C" . "CIRCLE"))))
      (unwind-protect
           (progn
             (clautolisp.autolisp-runtime:set-runtime-session-dialect
              session (clautolisp.autolisp-reader:find-autolisp-dialect :autocad-2022))
             (dolist (name '("L" "_L" "._L"))
               (is (null (%ct-aliased aliases (list name "0,0" "10,0" ""))) "autocad ~S" name))
             (is (null (%ct-aliased aliases '("C" "5,5" "2"))))
             (is (equal '("LINE") (%ct-aliased aliases '("_LINE" "0,0" "10,0" ""))))
             (is (equal '("LINE") (%ct-aliased aliases '("LINE" "0,0" "10,0" ""))))
             (clautolisp.autolisp-runtime:set-runtime-session-dialect
              session (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad-v27))
             (is (equal '("LINE") (%ct-aliased aliases '("L" "0,0" "10,0" ""))))
             (is (equal '("CIRCLE") (%ct-aliased aliases '("C" "5,5" "2")))))
        (clautolisp.autolisp-runtime:set-runtime-session-dialect
         session (clautolisp.autolisp-reader:autolisp-dialect-clautolisp))))))

;;; REINIT and the no-dash VPORTS -- reconciling cadgui-3-2d-parity slices 3l
;;; and 3k against master's cador (the epic's 2.5.138 / 2.5.137 "DONE" claims
;;; predated the 2.7.0 merge; these commands were absent from the merged tree).

(test reinit-reloads-the-specified-command-aliases
  ;; REINIT does, headless, what the products' re-initialization dialog does to
  ;; the command-alias (PGP) table: it puts the specified locale/product table
  ;; back, discarding a .pgp loaded earlier in the session.
  (let ((mock (make-cador)))
    (setf (clautolisp.cador::cador-session-command-aliases mock) '(("ZZ" . "ZOOM")))
    (clautolisp.autolisp-host:host-command mock '("_.REINIT"))
    (is (eq :specified (clautolisp.cador::cador-session-command-aliases mock)))))

(test vports-no-dash-splits-the-model-space-like-dash-vports
  ;; The no-dash VPORTS (the products' dialog spelling) resolves to the same
  ;; handler as -VPORTS, so it drives the model-space tiled configuration in the
  ;; headless build.
  (let ((plain (make-cador)) (dash (make-cador)))
    (clautolisp.autolisp-host:host-command plain '("_.VPORTS" "4"))
    (clautolisp.autolisp-host:host-command dash '("_.-VPORTS" "4"))
    (is (= 4 (length (clautolisp.cador::cador-model-viewports plain))))
    (is (equal (clautolisp.cador::cador-model-viewports plain)
               (clautolisp.cador::cador-model-viewports dash)))
    (is (eq (gethash "VPORTS" clautolisp.cador::*cador-commands*)
            (gethash "-VPORTS" clautolisp.cador::*cador-commands*)))))

(test bare-dialog-commands-alias-their-command-line-forms
  ;; The GUI dialog commands TABLE / DIMINSPECT / PLOT resolve, headless, to the
  ;; same handler as their -command-line forms, as VPORTS / QSELECT / REINIT do
  ;; (deferred-cadgui-* phase-3 reconciliation, 2.7.15).
  (is (eq (gethash "TABLE" clautolisp.cador::*cador-commands*)
          (gethash "-TABLE" clautolisp.cador::*cador-commands*)))
  (is (eq (gethash "DIMINSPECT" clautolisp.cador::*cador-commands*)
          (gethash "-DIMINSPECT" clautolisp.cador::*cador-commands*)))
  (is (eq (gethash "PLOT" clautolisp.cador::*cador-commands*)
          (gethash "-PLOT" clautolisp.cador::*cador-commands*))))

(test exportpdf-writes-a-pdf-of-the-current-space
  ;; EXPORTPDF (headless) writes the current space to a PDF via the -PLOT path
  ;; (deferred-cadgui-layouts-plotting phase-3 reconciliation, 2.7.16).
  (let ((mock (make-cador)))
    ;; give the model something to plot so the extents are non-degenerate
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 11 '(100.0d0 50.0d0 0.0d0))))
    (uiop:with-temporary-file (:pathname pdf :prefix "cador-exportpdf" :type "pdf")
      (ignore-errors (delete-file pdf))
      (clautolisp.autolisp-host:host-command mock (list "_.EXPORTPDF" (namestring pdf)))
      (is (probe-file pdf))
      (when (probe-file pdf)
        (with-open-file (in pdf :element-type '(unsigned-byte 8))
          (is (plusp (file-length in)))
          (let ((head (make-array 4 :element-type '(unsigned-byte 8))))
            (read-sequence head in)
            ;; a PDF file begins with the bytes "%PDF"
            (is (equalp head #(37 80 68 70)))))))))

;;; --- CADOR-EXIT-HOOK (GUI host QUIT / EXIT interception) ----------
;;;
;;; A GUI host (the cadgui Qt shell) installs CADOR-EXIT-HOOK so QUIT /
;;; EXIT routes to it instead of ending the process. Regression: the
;;; shell sets this slot at MDI startup; before it existed the live
;;; shell aborted with "Cannot find the external symbol CADOR-EXIT-HOOK
;;; in CLAUTOLISP.CADOR".

(test cador-exit-hook-routes-quit-to-the-host-instead-of-quitting
  (let* ((mock (make-cador))
         (calls '()))
    (setf (clautolisp.cador:cador-exit-hook mock)
          (lambda (host save) (push (list host save) calls)))
    ;; A fresh host has no modified drawing, so QUIT resolves no save
    ;; prompts and reaches the hook rather than the AutoLISP QUIT builtin.
    (clautolisp.cador::%cmd-quit mock '())
    (is (= 1 (length calls)))
    (is (eq mock (first (first calls))))
    (is (null (second (first calls))))))

;;; --- QDIM Edit sub-mode (feat-cador-qdim-edit-submode) ------------
;;;
;;; QDIM's Edit option removes (or adds) dimension points before the
;;; series is placed. cador's %cmd-qdim had no Edit sub-mode, so the
;;; cadgui QDIM action's replayed (command "QDIM" ... "Edit" ... "eXit"
;;; ...) had its "Edit"/"eXit" tokens refused and the trailing "eXit"
;;; ran the EXIT command, quitting the program before the offscreen
;;; qdimedit self-test could report -- "exit 0, no PASS/FAIL marker".

(test qdim-edit-removes-a-shared-station-then-dimensions-the-rest
  ;; Three end-to-end lines give the stations 0,10,25,40 (10 is shared by two
  ;; lines). Edit removes the station nearest (10,0) in the default Remove
  ;; sub-mode, eXit, then Continuous over the survivors 0,25,40 -> TWO linear
  ;; dimensions. Three would mean station 10 was not actually removed (removing
  ;; one of two coincident raw endpoints would leave the station standing), so
  ;; the count is the faithfulness check, not just "a dimension appeared".
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "25,0" "40,0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._qdim" "ALL" "" "Edit" "10,0" "eXit" "Continuous" "0,5"))
    (let ((kinds (clautolisp.cador:cador-scene-entity-kinds mock)))
      (is (= 3 (count :line kinds)))
      (is (= 2 (count :dimension kinds))))))

(test qdim-without-edit-dimensions-every-station
  ;; The same three lines WITHOUT Edit: all four stations 0,10,25,40 give THREE
  ;; continuous dimensions -- the control showing Edit is what drops one, and
  ;; that the non-Edit path is unchanged by the new &optional points argument.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "25,0" "40,0" ""))
    (clautolisp.autolisp-host:host-command
     mock '("._qdim" "ALL" "" "Continuous" "0,5"))
    (let ((kinds (clautolisp.cador:cador-scene-entity-kinds mock)))
      (is (= 3 (count :line kinds)))
      (is (= 3 (count :dimension kinds))))))

;;; --- QUIT save-on-quit prompt (fix-cador-quit-save-prompt) --------
;;;
;;; A bare QUIT / EXIT on a modified drawing (no disposition token)
;;; PROMPTS "Save changes? [Yes/No/Cancel]" rather than returning early,
;;; and Yes on an untitled drawing PROMPTS "Save drawing as:" -- keyword
;;; and file reads a GUI host surfaces as the save / file dialog (the
;;; offscreen quitdialog / quitsave self-tests), a TTY prompts, and a
;;; batch with no input reads EOF (= abort, the former behaviour). The
;;; disposition / path are still taken from COMMAND tokens when supplied.

(defun %quit-test-host ()
  "A cador with one modified (DBMOD>0) untitled drawing and an exit hook
that records the save dispositions it is handed instead of ending."
  (let ((mock (make-cador)) (calls '()))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (setf (clautolisp.cador:cador-exit-hook mock)
          (lambda (host save) (declare (ignore host)) (push save calls)))
    (values mock (lambda () calls))))

(test quit-bare-on-modified-drawing-prompts-and-No-discards-then-exits
  ;; A bare QUIT (empty tokens) with a modified drawing prompts; the prompt
  ;; stream answers "No" -> discard (nothing saved) but the exit hook still fires.
  (multiple-value-bind (mock calls) (%quit-test-host)
    (setf (clautolisp.cador:cador-prompt-stream mock)
          (make-string-input-stream (format nil "No~%")))
    (clautolisp.cador::%cmd-quit mock '())
    (is (= 1 (length (funcall calls))))
    (is (null (clautolisp.drawing:drawing-path (clautolisp.cador:cador-active-drawing mock))))))

(test quit-bare-on-modified-drawing-prompts-and-Cancel-aborts
  ;; "Cancel" at the prompt aborts the QUIT entirely -- the exit hook never fires.
  (multiple-value-bind (mock calls) (%quit-test-host)
    (setf (clautolisp.cador:cador-prompt-stream mock)
          (make-string-input-stream (format nil "Cancel~%")))
    (clautolisp.cador::%cmd-quit mock '())
    (is (= 0 (length (funcall calls))))))

(test quit-yes-on-untitled-prompts-for-the-save-path-then-exits
  ;; QUIT _Y (token) on an untitled drawing prompts "Save drawing as:"; the prompt
  ;; stream feeds a path -> the drawing is saved to it and the exit hook fires.
  (multiple-value-bind (mock calls) (%quit-test-host)
    (let ((path (format nil "~Acador-quit-test.dxf" (uiop:temporary-directory))))
      (setf (clautolisp.cador:cador-prompt-stream mock)
            (make-string-input-stream (format nil "~A~%" path)))
      (clautolisp.cador::%cmd-quit mock (list "_Y"))
      (is (= 1 (length (funcall calls))))
      (is (equal path (namestring (clautolisp.drawing:drawing-path
                                   (clautolisp.cador:cador-active-drawing mock))))))))

(test quit-bare-on-modified-drawing-with-no-input-aborts-rather-than-hangs
  ;; A batch host (no prompt stream) cannot answer: the keyword read is EOF, which
  ;; aborts the QUIT (the former return-early behaviour) -- it must not block.
  (multiple-value-bind (mock calls) (%quit-test-host)
    (setf (clautolisp.cador:cador-prompt-stream mock) nil)
    (clautolisp.cador::%cmd-quit mock '())
    (is (= 0 (length (funcall calls))))))

(test quit-yes-with-a-failing-save-reports-and-does-not-exit
  ;; QUIT _Y whose save-as path cannot be written (here a non-existent directory;
  ;; in the cadgui build a .dwg, which that build has no LibreDWG codec for): the
  ;; save errors, QUIT reports it and does NOT run the exit hook, and the drawing
  ;; stays modified -- rather than ending silently with the changes unwritten, or
  ;; looping because DBMOD stayed set (deferred-cadgui-quit-save-reprompt).
  (multiple-value-bind (mock calls) (%quit-test-host)
    (clautolisp.cador::%cmd-quit mock (list "_Y" "/no-such-dir-xyzzy-9137/cannot-write.dxf"))
    (is (= 0 (length (funcall calls))))                 ; the program did NOT exit
    (is (plusp (clautolisp.drawing:drawing-dbmod        ; the drawing is still modified
                (clautolisp.cador:cador-active-drawing mock))))))
