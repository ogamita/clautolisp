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

;;; cadgui-3 deliverable 1: LINE is a connected run. When the argument
;;; tokens run out without a terminator the command stays active and reads
;;; its remaining points through the prompt stream (the park seam); a
;;; trailing "" / nil ends it after exactly the points given.

(test command-line-no-terminator-reads-more-points-from-the-prompt
  ;; (command "_LINE" p1) with no terminator keeps asking: the next points
  ;; come from the prompt stream, RETURN ends the run.
  (let ((mock (cador-with-input '("5,5" "10,0" ""))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0"))
    ;; (0,0)->(5,5)->(10,0): two segments.
    (is (equal '("LINE" "LINE") (%ct-types mock)))))

(test command-line-terminator-does-not-read-the-prompt
  ;; A trailing "" ends the run after the given points; the queued line is
  ;; left for the next reader, not eaten as a third point.
  (let ((mock (cador-with-input '("99,99"))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (is (equal '("LINE") (%ct-types mock)))
    ;; The untouched queued line still reads back.
    (is (string= "99,99" (clautolisp.cador::read-prompt-line mock)))))

(test command-line-no-terminator-ends-at-end-of-input
  ;; No prompt stream (or end of it): the run ends gracefully on :eof, so a
  ;; non-interactive caller that passes no terminator still draws its
  ;; points -- backward compatible with the pre-parity engine.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "5,5"))
    (is (equal '("LINE") (%ct-types mock)))))

(test command-line-continuation-honours-close
  ;; Close typed during the continuation read shuts the loop.
  (let ((mock (cador-with-input '("1,0" "1,1" "_c"))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0"))
    ;; three points + Close = three segments.
    (is (equal '("LINE" "LINE" "LINE") (%ct-types mock)))))

;;; cadgui-3 slice 3b: the other draw commands share LINE's park-seam
;;; prompting. CIRCLE (centre, radius) and ARC (three points) are fixed-arity,
;;; so they prompt a fixed count; end of input ends the command.

(test command-circle-prompts-for-centre-and-radius
  ;; (command "_CIRCLE") with no args prompts for both.
  (let ((mock (cador-with-input '("5,5" "3"))))
    (clautolisp.autolisp-host:host-command mock '("._circle"))
    (is (equal '("CIRCLE") (%ct-types mock)))))

(test command-circle-prompts-for-the-radius-only
  ;; The centre is given; the radius is prompted.
  (let ((mock (cador-with-input '("3"))))
    (clautolisp.autolisp-host:host-command mock '("._circle" "5,5"))
    (is (equal '("CIRCLE") (%ct-types mock)))))

(test command-circle-radius-may-be-a-picked-point
  ;; A point answered to the radius prompt sets the radius to its distance
  ;; from the centre (here (5,5)->(8,5) = 3), so a CIRCLE is drawn.
  (let ((mock (cador-with-input '("8,5"))))
    (clautolisp.autolisp-host:host-command mock '("._circle" "5,5"))
    (is (equal '("CIRCLE") (%ct-types mock)))))

(test command-circle-no-input-draws-nothing
  ;; No prompt stream: end of input ends the command, nothing is drawn --
  ;; non-interactive back-compat (as for LINE).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle"))
    (is (null (%ct-types mock)))))

(test command-arc-prompts-for-its-three-points
  ;; (command "_ARC" p1) stays active and prompts for the other two points.
  (let ((mock (cador-with-input '("1,1" "2,0"))))
    (clautolisp.autolisp-host:host-command mock '("._arc" "0,0"))
    (is (equal '("ARC") (%ct-types mock)))))

(test command-quit-requests-host-exit-without-terminating
  ;; QUIT / EXIT fire HOST-REQUEST-EXIT (recorded on the host) and parse the
  ;; leading disposition token; they never terminate the calling thread.
  (let ((mock (make-cador)))
    (is (null (cador-exit-requested mock)))        ; nothing requested yet
    ;; _N -> exit without saving.
    (clautolisp.autolisp-host:host-command mock '("quit" "_n"))
    (is (eq :nosave (cador-exit-requested mock))))
  ;; EXIT is an alias; Y -> save; bare / RETURN -> prompt.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("exit" "_y"))
    (is (eq :save (cador-exit-requested mock))))
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("quit"))
    (is (eq :prompt (cador-exit-requested mock))))
  ;; An interactive host's global *CADOR-EXIT-HOOK* fallback is called with (HOST SAVE).
  (let ((mock (make-cador)) (seen '()))
    (let ((*cador-exit-hook* (lambda (h s) (push (cons h s) seen))))
      (clautolisp.autolisp-host:host-command mock '("quit" "_n")))
    (is (= 1 (length seen)))
    (is (eq mock (car (first seen))))
    (is (eq :nosave (cdr (first seen)))))
  ;; The per-host CADOR-EXIT-HOOK slot is preferred and also receives (HOST SAVE)
  ;; -- this is the path the GUI uses, since it crosses document threads.
  (let ((mock (make-cador)) (slot '()) (special '()))
    (setf (cador-exit-hook mock) (lambda (h s) (push (cons h s) slot)))
    (let ((*cador-exit-hook* (lambda (h s) (push (cons h s) special))))
      (clautolisp.autolisp-host:host-command mock '("exit" "_y")))
    (is (= 1 (length slot)))                       ; slot hook fired
    (is (eq :save (cdr (first slot))))
    (is (null special))))                          ; special NOT also fired (slot wins)

(test command-quit-nosave-discards-modified-and-exits
  ;; _N requests exit without saving: the modified drawing is left dirty.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (is (plusp (clautolisp.drawing:drawing-dbmod (cador-active-drawing mock))))
    (clautolisp.cador::%cmd-quit mock '("_N"))
    (is (eq :nosave (cador-exit-requested mock)))
    ;; still dirty -> nothing was written.
    (is (plusp (clautolisp.drawing:drawing-dbmod (cador-active-drawing mock))))))

(test command-quit-cancel-aborts-the-quit
  ;; Bare QUIT prompts per modified drawing; Cancel aborts -> no exit request.
  (let ((mock (cador-with-input '("Cancel"))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (clautolisp.cador::%cmd-quit mock '())
    (is (null (cador-exit-requested mock)))         ; aborted: exit never requested
    (is (plusp (clautolisp.drawing:drawing-dbmod (cador-active-drawing mock))))))

(test command-quit-no-modified-drawing-exits-at-once
  ;; A clean session exits with no prompt consumed.
  (let ((mock (cador-with-input '("Yes"))))         ; answer present but must NOT be read
    (clautolisp.cador::%cmd-quit mock '())
    (is (eq :prompt (cador-exit-requested mock)))
    ;; the prompt answer is untouched: a following getstring still reads "Yes".
    (let ((v (clautolisp.autolisp-host:host-getstring mock nil)))
      (is (and v (string= "Yes" (clautolisp.autolisp-runtime:autolisp-string-value v)))))))

(test command-quit-yes-saves-modified-titled-drawing
  ;; _Y saves every modified drawing; a titled one writes to its own file and the
  ;; DBMOD dirty flag clears.
  (let* ((mock (make-cador))
         (path "/home/claude/.claude/jobs/cfffa92a/tmp/quit-save-test.dxf")
         (drawing (cador-active-drawing mock)))
    (ignore-errors (delete-file path))
    (setf (clautolisp.drawing:drawing-path drawing) (pathname path))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (is (plusp (clautolisp.drawing:drawing-dbmod drawing)))
    (clautolisp.cador::%cmd-quit mock '("_Y"))
    (is (eq :save (cador-exit-requested mock)))
    (is (probe-file path))                          ; it wrote the file
    (is (zerop (clautolisp.drawing:drawing-dbmod drawing)))  ; and cleared DBMOD
    (ignore-errors (delete-file path))))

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
      ;; max-y == insertion y (nothing above), min-y == 44 (the line).
      (is (< (abs (- 50.0d0 (second max-corner))) 1d-9))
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
      (is (= 4 (%ct-group data 90))))))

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
      (is (= 0 (%ct-group data 66))))))                        ; no attributes

(test command-insert-consumes-attribute-values-and-keeps-flowing
  ;; A block with no attribute definitions (BLK is undefined here) swallows
  ;; trailing attribute-value tokens, and a command that follows them still
  ;; runs. Modelling happens only for a defined block carrying attdefs -- see
  ;; command-insert-instantiates-block-attributes-with-supplied-values.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._insert" "BLK" "0,0" "1" "1" "0" "V1" "V2" "" "._circle" "9,9" "1"))
    (is (equal '("INSERT" "CIRCLE") (%ct-types mock)))))

(defun %ct-make-attributed-block (mock name tag default)
  "Entmake a block definition NAME holding one non-constant ATTDEF (tag TAG,
default value DEFAULT at the origin). Returns nothing useful."
  (host-entmake mock (list (cons 0 "BLOCK") (cons 2 name) (cons 70 2)
                           (list 10 0.0d0 0.0d0 0.0d0)))
  (host-entmake mock (list (cons 0 "ATTDEF") (cons 8 "0")
                           (list 10 0.0d0 0.0d0 0.0d0) (cons 40 2.5d0)
                           (cons 1 default) (cons 2 tag) (cons 3 "Value?")
                           (cons 70 0)))
  (host-entmake mock (list (cons 0 "ENDBLK"))))

(test command-insert-instantiates-block-attributes-with-supplied-values
  ;; A defined block with one non-constant ATTDEF, inserted with a value token:
  ;; the reference carries group 66 = 1 and owns one ATTRIB (the supplied value,
  ;; translated to the insertion point) closed by a SEQEND -- all three in model
  ;; space (ENTNEXT walks header -> attrib -> seqend).
  (let ((mock (make-cador)))
    (%ct-make-attributed-block mock "TB" "NUM" "000")
    (clautolisp.autolisp-host:host-command
     mock '("._insert" "TB" "5,5" "1" "1" "0" "042"))
    (is (equal '("INSERT" "ATTRIB" "SEQEND") (%ct-types mock)))
    (let* ((ins (host-entnext mock nil))
           (att (host-entnext mock ins))
           (idata (host-entget mock ins))
           (adata (host-entget mock att)))
      (is (= 1 (%ct-group idata 66)))                                   ; attributes follow
      (is (string= "NUM" (autolisp-string-value (%ct-group adata 2))))  ; tag
      (is (string= "042" (autolisp-string-value (%ct-group adata 1))))  ; the supplied value
      (let ((p (%ct-group adata 10)))                                   ; at the insertion point
        (is (< (abs (- 5.0d0 (first p))) 1d-9))
        (is (< (abs (- 5.0d0 (second p))) 1d-9))))))

(test command-insert-uses-attribute-defaults-when-values-omitted
  ;; When no value token is supplied (a following command ends the attribute
  ;; prompts), each ATTRIB takes the attdef default, and the following command
  ;; still runs.
  (let ((mock (make-cador)))
    (%ct-make-attributed-block mock "TB2" "REV" "A")
    (clautolisp.autolisp-host:host-command
     mock '("._insert" "TB2" "0,0" "1" "1" "0" "._circle" "9,9" "1"))
    (is (equal '("INSERT" "ATTRIB" "SEQEND" "CIRCLE") (%ct-types mock)))
    (let* ((ins (host-entnext mock nil))
           (att (host-entnext mock ins)))
      (is (string= "A" (autolisp-string-value
                        (%ct-group (host-entget mock att) 1)))))))      ; default value

(test command-base-sets-the-insertion-base-point
  ;; BASE reads one point and stores it in the INSBASE sysvar as a 3D point.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._base" "3,4"))
    (let ((b (host-getvar mock "INSBASE")))
      (is (< (abs (- 3.0d0 (first b))) 1d-9))
      (is (< (abs (- 4.0d0 (second b))) 1d-9))
      (is (< (abs (- 0.0d0 (third b))) 1d-9)))))

(test command-minsert-creates-an-arrayed-block-reference
  ;; MINSERT reads the INSERT head (name, point, scale, rotation) then the array
  ;; (rows, columns, row spacing, column spacing) and emits one INSERT entity
  ;; carrying the grid: group 70 = columns, 71 = rows, 44 = column spacing,
  ;; 45 = row spacing, 66 = 0 (an array cannot carry attributes).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._minsert" "AB" "0,0" "1" "1" "0" "2" "3" "10" "20"))
    (let ((data (%ct-last-data mock)))
      (is (string= "INSERT" (autolisp-string-value (%ct-group data 0))))
      (is (string= "AB" (autolisp-string-value (%ct-group data 2))))
      (is (= 3 (%ct-group data 70)))                            ; columns
      (is (= 2 (%ct-group data 71)))                            ; rows
      (is (< (abs (- 20.0d0 (%ct-group data 44))) 1d-9))        ; column spacing
      (is (< (abs (- 10.0d0 (%ct-group data 45))) 1d-9))        ; row spacing
      (is (= 0 (%ct-group data 66))))))                         ; no attributes

(test command-attdef-defines-an-attribute
  ;; ATTDEF TAG PROMPT DEFAULT POINT HEIGHT ROTATION emits one ATTDEF entity:
  ;; tag on group 2 (upcased), prompt on 3, default value on 1, flags 0 on 70,
  ;; placed like TEXT (10 point, 40 height, 50 rotation in radians).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._attdef" "qty" "Enter quantity" "1" "2,3" "0.5" "0"))
    (let ((data (%ct-last-data mock)))
      (is (string= "ATTDEF" (autolisp-string-value (%ct-group data 0))))
      (is (string= "QTY" (autolisp-string-value (%ct-group data 2))))      ; upcased tag
      (is (string= "Enter quantity" (autolisp-string-value (%ct-group data 3))))
      (is (string= "1" (autolisp-string-value (%ct-group data 1))))        ; default value
      (is (= 0 (%ct-group data 70)))                                       ; plain visible
      (let ((p (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first p))) 1d-9))
        (is (< (abs (- 3.0d0 (second p))) 1d-9)))
      (is (< (abs (- 0.5d0 (%ct-group data 40))) 1d-9))                    ; height
      (is (< (abs (- 0.0d0 (%ct-group data 50))) 1d-9)))))                 ; rotation

(test command-rename-layer-updates-record-entity-and-clayer
  ;; RENAME LAYER re-keys the layer table, rewrites group 8 on every entity that
  ;; was on the old layer, and follows the rename into the CLAYER sysvar.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._-layer" "_m" "FOO" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (is (string= "FOO" (clautolisp.cador::%sysvar-value mock "CLAYER" nil))) ; precondition
    (clautolisp.autolisp-host:host-command mock '("._rename" "layer" "FOO" "BAR"))
    (is (not (null (clautolisp.cador::cador-find-table-record mock :layer "BAR"))))
    (is (null (clautolisp.cador::cador-find-table-record mock :layer "FOO")))
    (is (string= "BAR" (autolisp-string-value (%ct-group (%ct-last-data mock) 8))))
    (is (string= "BAR" (clautolisp.cador::%sysvar-value mock "CLAYER" nil)))))

(test command-rename-linetype-updates-entity-and-layer-references
  ;; RENAME LTYPE rewrites group 6 on every entity that used the linetype and on
  ;; any layer record whose own default linetype (group 6) named it.
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.drawing:make-symbol-table-record
           :kind :ltype :name "DASHED" :data (list (cons 2 "DASHED"))))
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.drawing:make-symbol-table-record
           :kind :layer :name "L1" :data (list (cons 2 "L1") (cons 6 "DASHED"))))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0") (cons 6 "DASHED")
                             (list 10 0.0d0 0.0d0 0.0d0)
                             (list 11 1.0d0 0.0d0 0.0d0)))
    (clautolisp.autolisp-host:host-command mock '("._rename" "ltype" "DASHED" "DOTTED"))
    (is (not (null (clautolisp.cador::cador-find-table-record mock :ltype "DOTTED"))))
    (is (null (clautolisp.cador::cador-find-table-record mock :ltype "DASHED")))
    ;; the line's linetype followed the rename
    (is (string= "DOTTED" (autolisp-string-value (%ct-group (%ct-last-data mock) 6))))
    ;; and so did the layer record's default linetype (group 6)
    (let* ((layer (clautolisp.cador::cador-find-table-record mock :layer "L1"))
           (pair (assoc 6 (clautolisp.drawing:symbol-table-record-data layer))))
      (is (string= "DOTTED" (cdr pair))))))

(test command-purge-drops-unreferenced-keeps-used-and-protected
  ;; PURGE LAYER removes layer records no entity is on, but keeps a referenced
  ;; layer and the undeletable default "0".
  (let ((mock (make-cador)))
    (dolist (name '("0" "USED" "UNUSED"))
      (clautolisp.cador::cador-add-table-record
       mock (clautolisp.drawing:make-symbol-table-record
             :kind :layer :name name :data (list (cons 2 name)))))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "USED")
                             (list 10 0.0d0 0.0d0 0.0d0)
                             (list 11 1.0d0 0.0d0 0.0d0)))
    (clautolisp.autolisp-host:host-command mock '("._purge" "layer"))
    (is (null (clautolisp.cador::cador-find-table-record mock :layer "UNUSED")))      ; dropped
    (is (not (null (clautolisp.cador::cador-find-table-record mock :layer "USED"))))  ; referenced
    (is (not (null (clautolisp.cador::cador-find-table-record mock :layer "0"))))))   ; protected default

(test command-insert-without-attributes-leaves-no-open-complex-run
  ;; Regression: an INSERT opens a complex run unconditionally; a block with no
  ;; attributes must close it (as InsertBlock does) so a later entity is not
  ;; wrongly linked as a subentity.
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "BLOCK") (cons 2 "PLAIN") (cons 70 0)
                             (list 10 0.0d0 0.0d0 0.0d0)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (list 10 0.0d0 0.0d0 0.0d0)
                             (list 11 1.0d0 0.0d0 0.0d0)))
    (host-entmake mock (list (cons 0 "ENDBLK")))
    (clautolisp.autolisp-host:host-command mock '("._insert" "PLAIN" "0,0"))
    (is (null (clautolisp.cador::cador-open-complex-handle mock)))))

(test command-vports-no-dash-shares-the-tiled-config-handler
  ;; VPORTS (the vendors' dialog spelling) resolves to the same complete tiled
  ;; viewport-configuration handler as -VPORTS in the headless/TUI build.
  (let ((vports (gethash "VPORTS" clautolisp.cador::*cador-commands*))
        (-vports (gethash "-VPORTS" clautolisp.cador::*cador-commands*)))
    (is (not (null vports)))
    (is (eq vports -vports))))

(test command-vports-no-dash-splits-like-dash-vports
  ;; and it drives the same behaviour: a 2-way vertical split through either
  ;; spelling yields the same (more-than-one) viewport configuration.
  (let ((a (make-cador)) (b (make-cador)))
    (clautolisp.autolisp-host:host-command a '("._-vports" "2" "_V"))
    (clautolisp.autolisp-host:host-command b '("._vports" "2" "_V"))
    (is (> (length (clautolisp.autolisp-host:host-viewports b)) 1))
    (is (equal (clautolisp.autolisp-host:host-viewports a)
               (clautolisp.autolisp-host:host-viewports b)))))

(test command-dimlinear-creates-an-associative-dimension
  ;; DIMLINEAR (0,0)-(10,0), dimension line at (5,3): a DIMENSION entity that
  ;; references an anonymous *D block, group-70 type 0 (linear) | 32 (block
  ;; reference), measuring the X span 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (let ((blk (autolisp-string-value (%ct-group data 2))))
        (is (and (>= (length blk) 2) (string= "*D" (subseq blk 0 2)))))  ; anonymous *D block
      (is (= 32 (%ct-group data 70)))                                     ; 0 linear | 32 block ref
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-9)))))               ; measurement

(test command-dimaligned-measures-the-true-distance
  ;; DIMALIGNED (0,0)-(3,4): a DIMENSION of group-70 type 1 (aligned) | 32,
  ;; measuring the true distance 5 regardless of the dimension-line point.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimaligned" "0,0" "3,4" "4,-3"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (= 33 (%ct-group data 70)))                                     ; 1 aligned | 32 block ref
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-9)))))                ; |(3,4)-(0,0)| = 5

(test command-dim-line-aligned-override-builds-an-aligned-dimension
  ;; The token sequence the cadgui GUI DIM form feeds for a per-object override:
  ;; (._dim <pick-on-line> "Aligned" <placement>). A diagonal LINE (0,0)-(4,3) picked
  ;; at its midpoint, Aligned override, placement (5,5): the engine builds an ALIGNED
  ;; dimension (group-70 type 1 aligned | 32 block ref = 33) measuring the true length 5,
  ;; not the axis span. This is exactly (apply 'command (list "DIM" ename "Aligned" pt)).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "4,3" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "2,1.5" "Aligned" "5,5"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (= 33 (%ct-group data 70)))                                   ; aligned | block ref
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-9)))))              ; true length 5

(test command-dim-circle-radius-override-builds-a-radius-dimension
  ;; A CIRCLE's DIM default is a diameter dimension; the Radius override flips it. The
  ;; GUI token sequence (._dim <pick-on-circle> "Radius" <placement>): a radius DIMENSION
  ;; (AcDbRadialDimension, group-70 type 4 | 32 = 36) measuring the radius 5.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "Radius" "8,0"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (= 36 (%ct-group data 70)))                                   ; radial | block ref
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-9)))))              ; radius 5

(test command-dim-circle-jogged-override-builds-a-jogged-dimension
  ;; The GUI DIM Jogged override feeds (._dim <pick-on-circle> "Jogged" <centre-override>
  ;; <dimension-line> <jog>). A circle r5 at the origin, centre override (5,5), dimension
  ;; line (15,0), jog (10,5): a jogged radius DIMENSION (AcDbRadialDimensionLarge, group-70
  ;; type 4 | 32 = 36) whose group-13 is the centre override, measuring the radius 5.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "Jogged" "5,5" "15,0" "10,5"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (= 36 (%ct-group data 70)))                                   ; radial-large | block ref
      (let ((co (%ct-group data 13)))                                   ; the centre override
        (is (and co (< (abs (- 5.0d0 (first co))) 1d-9)
                    (< (abs (- 5.0d0 (second co))) 1d-9))))
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-9)))))              ; radius 5

(test command-dimcontinue-chains-from-the-previous-second-origin
  ;; DIMLINEAR (0,0)-(10,0) with the line at (5,2), then DIMCONTINUE to (20,0):
  ;; a second DIMENSION whose first extension origin (13) is the previous second
  ;; origin (10,0) and second origin (14) is (20,0), measuring the span 10, with
  ;; its dimension line collinear (y = 2).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,2"))
    (clautolisp.autolisp-host:host-command mock '("._dimcontinue" "20,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (< (abs (- 10.0d0 (first (%ct-group data 13)))) 1d-9))        ; 13 = previous 14
      (is (< (abs (- 20.0d0 (first (%ct-group data 14)))) 1d-9))
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-9))                ; span 10
      (is (< (abs (- 2.0d0 (second (%ct-group data 10)))) 1d-9)))))     ; collinear, y = 2

(test command-dimbaseline-shares-the-first-origin-and-offsets-the-line
  ;; DIMLINEAR (0,0)-(10,0) line at (5,2), then DIMBASELINE to (20,0): a DIMENSION
  ;; sharing the first origin (0,0), second origin (20,0), measuring 20, with its
  ;; dimension line stacked beyond the previous one (y > 2).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,2"))
    (clautolisp.autolisp-host:host-command mock '("._dimbaseline" "20,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- 0.0d0 (first (%ct-group data 13)))) 1d-9))         ; shared first origin
      (is (< (abs (- 20.0d0 (first (%ct-group data 14)))) 1d-9))
      (is (< (abs (- 20.0d0 (%ct-group data 42))) 1d-9))                ; span 20
      (is (> (second (%ct-group data 10)) 2.0d0)))))                    ; line offset beyond y=2

(test command-dimcontinue-without-a-base-dimension-is-a-no-op
  ;; DIMCONTINUE with no prior dimension creates nothing (and does not error).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimcontinue" "20,0" ""))
    (is (null (%ct-types mock)))))

(test command-dimcontinue-undo-erases-the-last-segment
  ;; DIMLINEAR, then DIMCONTINUE to 20,0 and 30,0, then Undo: the 30,0 segment is
  ;; erased and the chain cursor steps back, leaving the original + the 20,0
  ;; segment live (two DIMENSIONs), the last one ending at the 20,0 origin.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,2"))
    (clautolisp.autolisp-host:host-command mock '("._dimcontinue" "20,0" "30,0" "_u" ""))
    (is (= 2 (count "DIMENSION" (%ct-types mock) :test #'string=)))
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- 20.0d0 (first (%ct-group data 14)))) 1d-9)))))

(test command-dimbaseline-select-chooses-a-different-base
  ;; Two separate linear dims -- A at x~0, B at x~100 (the most recent). DIMBASELINE
  ;; Select dim A (picked at its dimension-line point 5,2) then a point: the new
  ;; baseline shares A's first origin (0,0), not the most-recent dim B's (100,0).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,2"))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "100,0" "110,0" "105,2"))
    (clautolisp.autolisp-host:host-command mock '("._dimbaseline" "_s" "5,2" "20,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- 0.0d0 (first (%ct-group data 13)))) 1d-9))        ; A's first origin, not 100
      (is (< (abs (- 20.0d0 (first (%ct-group data 14)))) 1d-9)))))

(test command-dimradius-creates-a-radial-dimension
  ;; A circle centre (0,0) r 5; DIMRADIUS picks it (a point on it) and the text at
  ;; (10,0): a DIMENSION of group-70 type 4 (radius) | 32, measuring the radius 5.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
    (is (equal '("CIRCLE" "DIMENSION") (%ct-types mock)))                 ; block members excluded
    (let ((data (%ct-last-data mock)))
      (is (= 36 (%ct-group data 70)))                                     ; 4 radius | 32
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-9)))))                ; R = 5

(test command-dimdiameter-measures-twice-the-radius
  ;; DIMDIAMETER on the same circle: type 3 (diameter) | 32, measuring 2R = 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimdiameter" "5,0" "10,0"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (= 35 (%ct-group data 70)))                                     ; 3 diameter | 32
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-9)))))               ; diameter = 10

(test command-dimarc-measures-the-arc-length
  ;; A quarter arc (centre 0,0, r 10, 0..90 deg) has length 10 * pi/2 = 15.708.
  ;; DIMARC picks it (a point on it at 10,0) with the dimension location at
  ;; (20,20): an arc-length DIMENSION (group-70 type 5 | 32), measuring the arc
  ;; length. (The DIMARCSYM symbol is a separate glyph, not in the text --
  ;; probe-dimarc -- so the measurement text is composed like a linear one.)
  (let ((mock (make-cador)))
    (setf (sysvar-cell-value (cador-sysvar mock "DIMLUNIT")) 2)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMDEC")) 1)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 0)
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
    (clautolisp.autolisp-host:host-command mock '("._dimarc" "10,0" "20,20"))
    (is (equal '("ARC" "DIMENSION") (%ct-types mock)))                 ; block members excluded
    (let ((data (%ct-last-data mock)))
      (is (= 37 (%ct-group data 70)))                                  ; 5 arc | 32
      (is (< (abs (- (* 10.0d0 (/ pi 2.0d0)) (%ct-group data 42))) 1d-3)))))  ; arc length

(test command-dimjogged-measures-the-radius-with-a-jog
  ;; DIMJOGGED on a circle r 5: pick it (5,0), centre location override (2,2),
  ;; dimension line (10,0), jog (7,1): a radius DIMENSION (group-70 type 4 | 32)
  ;; measuring R = 5, text identical to a plain DIMRADIUS.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimjogged" "5,0" "2,2" "10,0" "7,1"))
    (is (equal '("CIRCLE" "DIMENSION") (%ct-types mock)))
    (let ((data (%ct-last-data mock)))
      (is (= 36 (%ct-group data 70)))                                  ; 4 radius | 32
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-9)))))             ; R = 5

(test command-dimensions-carry-their-dxf-definition-points
  ;; item 5 (deferred-cadgui-dimensioning-depth): every dimension type stores its
  ;; DXF definition points, per the Autodesk DXF DIMENSION reference --
  ;;   linear / aligned : 13 / 14 the two extension-line origins;
  ;;   radius           : 10 the centre, 15 the point on the arc;
  ;;   diameter         : 10 the point opposite the first, 15 the first point;
  ;;   3-point angular  : 10 the dimension-arc location, 13 / 14 the rays, 15 the vertex;
  ;;   ordinate         : 10 the UCS origin, 13 the feature, 14 the leader endpoint.
  (flet ((pt~ (g x y)
           (and (consp g)
                (< (abs (- (first g) x)) 1d-6) (< (abs (- (second g) y)) 1d-6))))
    ;; linear: extension origins (0,0) and (10,0)
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((d (%ct-last-data mock)))
        (is (string= "DIMENSION" (autolisp-string-value (%ct-group d 0))))
        (is (pt~ (%ct-group d 13) 0.0d0 0.0d0))
        (is (pt~ (%ct-group d 14) 10.0d0 0.0d0))))
    ;; radius: 10 centre (0,0), 15 arc point (5,0)
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
      (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
      (let ((d (%ct-last-data mock)))
        (is (pt~ (%ct-group d 10) 0.0d0 0.0d0))
        (is (pt~ (%ct-group d 15) 5.0d0 0.0d0))))
    ;; diameter: 10 opposite point (-5,0), 15 first point (5,0)
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
      (clautolisp.autolisp-host:host-command mock '("._dimdiameter" "5,0" "10,0"))
      (let ((d (%ct-last-data mock)))
        (is (pt~ (%ct-group d 10) -5.0d0 0.0d0))
        (is (pt~ (%ct-group d 15) 5.0d0 0.0d0))))
    ;; 3-point angular: 10 arc location (3,3), 13 ray1 (5,0), 14 ray2 (0,5), 15 vertex (0,0)
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimangular" "0,0" "5,0" "0,5" "3,3"))
      (let ((d (%ct-last-data mock)))
        (is (pt~ (%ct-group d 10) 3.0d0 3.0d0))
        (is (pt~ (%ct-group d 13) 5.0d0 0.0d0))
        (is (pt~ (%ct-group d 14) 0.0d0 5.0d0))
        (is (pt~ (%ct-group d 15) 0.0d0 0.0d0))))
    ;; ordinate: 10 origin (0,0), 13 feature (4,7), 14 leader endpoint (4,12)
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimordinate" "4,7" "4,12"))
      (let ((d (%ct-last-data mock)))
        (is (pt~ (%ct-group d 10) 0.0d0 0.0d0))
        (is (pt~ (%ct-group d 13) 4.0d0 7.0d0))
        (is (pt~ (%ct-group d 14) 4.0d0 12.0d0))))
    ;; rotated-dimension angle groups 50 / 52 (RADIANS, probe-dimdefpoints):
    ;; a horizontal DIMLINEAR has rotation 50 = 0, oblique 52 = 0 ...
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((d (%ct-last-data mock)))
        (is (< (abs (- (%ct-group d 50) 0.0d0)) 1d-9))
        (is (< (abs (- (%ct-group d 52) 0.0d0)) 1d-9))))
    ;; ... a vertical DIMLINEAR has rotation 50 = pi/2 ...
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "0,10" "3,5"))
      (let ((d (%ct-last-data mock)))
        (is (< (abs (- (%ct-group d 50) (/ pi 2.0d0))) 1d-9))))
    ;; ... and an ALIGNED dimension carries no rotation group at all.
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimaligned" "0,0" "10,5" "3,8"))
      (let ((d (%ct-last-data mock)))
        (is (null (%ct-group d 50)))))
    ;; arc dimension (quarter arc r10 at the origin): 13 arc start (10,0), 14 arc
    ;; end (0,10), 15 the centre (0,0) -- probe-dimdefpoints.
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command
       mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
      (clautolisp.autolisp-host:host-command mock '("._dimarc" "10,0" "20,20"))
      (let ((d (%ct-last-data mock)))
        (is (pt~ (%ct-group d 13) 10.0d0 0.0d0))
        (is (pt~ (%ct-group d 14) 0.0d0 10.0d0))
        (is (pt~ (%ct-group d 15) 0.0d0 0.0d0))))
    ;; jogged dimension (circle r5 at origin, centre override (5,5), dimension line
    ;; (15,0)): 13 the centre override (5,5), 15 the chord point on the circle --
    ;; (0,0)+5*unit(15,0) = (5,0) -- and 14 the jog vertex = midpoint(13,15) = (5,2.5).
    ;; Measured on BricsCAD V26 (probe-dimdefpoints: 13=(5,5) 15=(5,0) 14=(5,2.5)); AutoCAD
    ;; puts 15 elsewhere on the curve but also reports 14 = midpoint(13,15).
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
      (clautolisp.autolisp-host:host-command mock '("._dimjogged" "5,0" "5,5" "15,0" "10,2"))
      (let ((d (%ct-last-data mock)))
        (is (pt~ (%ct-group d 13) 5.0d0 5.0d0))
        (is (pt~ (%ct-group d 14) 5.0d0 2.5d0))
        (is (pt~ (%ct-group d 15) 5.0d0 0.0d0))))))

(test command-dimcontinue-chains-angular-dimensions
  ;; Angular DIMCONTINUE: the base is a 3-point angular dimension (vertex (0,0),
  ;; rays to (5,0) and (0,5) = 90 deg). Continuing with a new ray endpoint (-5,5)
  ;; adds another angular dimension sharing the vertex (group 15) and taking the
  ;; base's second ray (0,5) as its first (group 13), the new point (-5,5) as its
  ;; second (group 14) -- measuring 45 deg. Verified on AutoCAD 2022 and BricsCAD
  ;; V26 (probe-dimdefpoints). The segment is angular (group-70 type 5), not linear
  ;; (type 0): the chain dispatches on the base's group-70 type AND subclass, so an
  ;; angular dimension, which also carries 13 / 14, is never built as a linear one.
  (flet ((pt~ (g x y)
           (and (consp g)
                (< (abs (- (first g) x)) 1d-6) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimangular" "0,0" "5,0" "0,5" "3,3"))
      (clautolisp.autolisp-host:host-command mock '("._dimcontinue" "-5,5" ""))
      (let ((d (%ct-last-data mock)))
        (is (string= "DIMENSION" (autolisp-string-value (%ct-group d 0))))
        (is (= 5 (logand (%ct-group d 70) 7)))        ; 3-point angular, not linear
        (is (pt~ (%ct-group d 13) 0.0d0 5.0d0))        ; base's second ray
        (is (pt~ (%ct-group d 14) -5.0d0 5.0d0))       ; the new ray
        (is (pt~ (%ct-group d 15) 0.0d0 0.0d0))        ; shared vertex
        (is (< (abs (- 45.0d0 (%ct-group d 42))) 1d-3))))))  ; angle text = 45 deg

(test command-dimbaseline-chains-angular-dimensions
  ;; Angular DIMBASELINE: from the same base (vertex (0,0), rays (5,0) and (0,5)),
  ;; DIMBASELINE with a new ray endpoint (-5,5) adds an angular dimension sharing
  ;; the vertex (15) and taking the base's FIRST ray (5,0) as its first (group 13)
  ;; -- unlike continue, which takes the SECOND -- the new point (-5,5) as its
  ;; second (group 14), measuring 135 deg. The dimension arc steps out by DIMDLI.
  ;; Verified identical on AutoCAD 2022 and BricsCAD V26 (probe-dimdefpoints):
  ;; baseline NEW 13 = base 13 (first ray), continue NEW 13 = base 14 (second ray).
  (flet ((pt~ (g x y)
           (and (consp g)
                (< (abs (- (first g) x)) 1d-6) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimangular" "0,0" "5,0" "0,5" "3,3"))
      (clautolisp.autolisp-host:host-command mock '("._dimbaseline" "-5,5" ""))
      (let ((d (%ct-last-data mock)))
        (is (= 5 (logand (%ct-group d 70) 7)))        ; 3-point angular
        (is (pt~ (%ct-group d 13) 5.0d0 0.0d0))        ; base's FIRST ray (not the second)
        (is (pt~ (%ct-group d 14) -5.0d0 5.0d0))       ; the new ray
        (is (pt~ (%ct-group d 15) 0.0d0 0.0d0))        ; shared vertex
        (is (< (abs (- 135.0d0 (%ct-group d 42))) 1d-3))))))  ; angle 0 deg -> 135 deg

(test command-dimtedit-repositions-dimension-text
  ;; DIMTEDIT moves an existing dimension's measurement text. On a horizontal
  ;; DIMLINEAR between (0,0) and (10,0) with the dimension line at y=3 (cador stores
  ;; group 10 = the midpoint (5,3); the text sits DIMGAP=0.09 above it):
  ;; a picked point places the text (group 11) there and sets the user-placed flag
  ;; (group-70 bit 128); Home / Left / Right / Center all return group 11 to the
  ;; centred default and clear the flag; Angle sets the text rotation (group 53,
  ;; radians). Left / Right additionally justify the DRAWN MTEXT member to the ends
  ;; of the dimension line while group 11 stays centred -- matching AutoCAD 2022
  ;; (probe-results/autocad/ms-windows/20261221T235844Z: picked point -> 70=160,
  ;; 11=the point; Left/Right/Center -> 70=32, 11 x stays centred; Angle -> 53 in
  ;; radians).
  (flet ((pt~ (g x y)
           (and (consp g)
                (< (abs (- (first g) x)) 1d-6) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador))
          (gap 0.09d0))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((ename (clautolisp.autolisp-host:host-entlast mock)))
        (flet ((d () (clautolisp.autolisp-host:host-entget mock ename))
               (mem10 ()
                 (clautolisp.cador::%entity-group-value
                  (clautolisp.cador::%dimension-mtext-member
                   mock (clautolisp.cador::cador-find-entity-by-handle
                         mock (clautolisp.autolisp-runtime:autolisp-ename-value ename)))
                  10))
               (tedit (&rest opts)
                 (clautolisp.autolisp-host:host-command
                  mock (list* "._dimtedit" ename opts))))
          ;; baseline: centred text, no user-placed flag
          (is (pt~ (%ct-group (d) 11) 5.0d0 (+ 3.0d0 gap)))
          (is (not (logtest (or (%ct-group (d) 70) 0) 128)))
          ;; a picked point: text goes there, flag set
          (tedit "8,8")
          (is (pt~ (%ct-group (d) 11) 8.0d0 8.0d0))
          (is (logtest (%ct-group (d) 70) 128))
          ;; Home: back to centred default, flag cleared
          (tedit "_home")
          (is (pt~ (%ct-group (d) 11) 5.0d0 (+ 3.0d0 gap)))
          (is (not (logtest (%ct-group (d) 70) 128)))
          ;; Left / Right: group 11 stays centred + flag clear (vendor), but the
          ;; DRAWN member moves to the dimension-line ends, same side as before
          (tedit "_left")
          (is (pt~ (%ct-group (d) 11) 5.0d0 (+ 3.0d0 gap)))
          (is (not (logtest (%ct-group (d) 70) 128)))
          (is (pt~ (mem10) 0.0d0 (+ 3.0d0 gap)))
          (tedit "_right")
          (is (pt~ (%ct-group (d) 11) 5.0d0 (+ 3.0d0 gap)))
          (is (pt~ (mem10) 10.0d0 (+ 3.0d0 gap)))
          ;; Angle 45: text rotation on group 53 (radians)
          (tedit "_angle" "45")
          (is (< (abs (- (%ct-group (d) 53) (/ pi 4))) 1d-9)))))))

(test command-dimedit-edits-dimensions
  ;; DIMEDIT on a horizontal DIMLINEAR (measurement 10): New overrides the text --
  ;; both the group-1 value and the drawn MTEXT member; <> substitutes the measured
  ;; value and "" restores it (recomputed from group 42, not read from the already
  ;; overwritten member). Rotate sets the text rotation (group 53, radians); Oblique
  ;; slants the drawn extension lines to the obliquing angle and -- matching AutoCAD
  ;; 2022 (probe-dimoblique) -- does NOT change group 52. New / Rotate read their
  ;; argument before the selection, Oblique after it.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let* ((ename (clautolisp.autolisp-host:host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ename)))
           (meas0 (clautolisp.cador::%entity-group-value
                   (clautolisp.cador::%dimension-mtext-member mock entity) 1)))
      (flet ((d () (clautolisp.autolisp-host:host-entget mock ename))
             (memstr () (clautolisp.cador::%entity-group-value
                         (clautolisp.cador::%dimension-mtext-member mock entity) 1)))
        ;; New <text>: override both the group-1 value and the drawn text
        (clautolisp.autolisp-host:host-command
         mock (list "._dimedit" "_New" "FOO" ename ""))
        (is (string= "FOO" (autolisp-string-value (%ct-group (d) 1))))
        (is (string= "FOO" (memstr)))
        ;; New with <>: substitutes the measured value
        (clautolisp.autolisp-host:host-command
         mock (list "._dimedit" "_New" "A<>B" ename ""))
        (is (string= (concatenate 'string "A" meas0 "B") (memstr)))
        ;; New "": restores the measurement, recomputed (not the overwritten member)
        (clautolisp.autolisp-host:host-command
         mock (list "._dimedit" "_New" "" ename ""))
        (is (string= meas0 (memstr)))
        (is (string= "" (autolisp-string-value (%ct-group (d) 1))))
        ;; Rotate 30: text rotation on group 53 (radians)
        (clautolisp.autolisp-host:host-command
         mock (list "._dimedit" "_Rotate" "30" ename ""))
        (is (< (abs (- (%ct-group (d) 53) (/ pi 6))) 1d-9))
        ;; Oblique 15: slants the extension lines; selection THEN angle. Group 52 is
        ;; NOT touched (AutoCAD 2022 leaves it at its creation value, probe-dimoblique);
        ;; cador emits no group 52 for an un-obliqued dim, so it stays absent / zero --
        ;; the obliquing angle is NOT recorded there.
        (progn
          (clautolisp.autolisp-host:host-command
           mock (list "._dimedit" "_Oblique" ename "" "15"))
          (let ((v52 (%ct-group (d) 52)))
            (is (or (null v52) (< (abs v52) 1d-9))))
          ;; the dimension-line midpoint shifts to the slanted-ray crossing at the
          ;; offset level: nmid.x = 5 + offset*cot(theta), offset 3, theta = pi/12
          (is (< (abs (- (first (%ct-group (d) 10))
                         (+ 5.0d0 (* 3.0d0 (/ (cos (/ pi 12)) (sin (/ pi 12)))))))
                 1d-4))
          ;; and an extension line is now genuinely slanted (distinct endpoint x AND y)
          (let ((slanted nil))
            (dolist (m (clautolisp.drawing:block-entities
                        (clautolisp.cador::cador-active-drawing mock)
                        (clautolisp.cador::%entity-group-value entity 2)))
              (let ((a (clautolisp.cador::%entity-group-value m 10))
                    (b (clautolisp.cador::%entity-group-value m 11)))
                (when (and (consp a) (consp b)
                           (numberp (first a)) (numberp (first b))
                           (> (abs (- (first a) (first b))) 0.01d0)
                           (> (abs (- (second a) (second b))) 0.01d0))
                  (setf slanted t))))
            (is (not (null slanted)))))))))

(test command-dimspace-equalises-parallel-spacing
  ;; DIMSPACE on three stacked horizontal DIMLINEARs over (0,0)-(10,0) at dimension-
  ;; line heights y = 3, 6, 10. Select the lowest as the base; space the other two.
  ;; The base line stays; a value V stacks the others at base+V, base+2V (ordered by
  ;; distance from the base); 0 aligns all onto the base; Auto = 2*DIMTXT*DIMSCALE.
  ;; Vendor: AutoCAD 2022 (probe-dimspace,
  ;; probe-results/autocad/ms-windows/20261222T001015Z) -- V=2 -> y 3,5,7; V=0 ->
  ;; 3,3,3; Auto -> base + k*(2*text height).
  (flet ((y~ (g y) (and (consp g) (< (abs (- (second g) y)) 1d-6))))
    (labels ((stack (mock)
               ;; horizontal dims (dim-line point near the midpoint x, offset in y so
               ;; cador's horizontal/vertical heuristic picks horizontal) at y=3,6,10.
               (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
               (let ((b (clautolisp.autolisp-host:host-entlast mock)))
                 (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,6"))
                 (let ((d2 (clautolisp.autolisp-host:host-entlast mock)))
                   (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,10"))
                   (list b d2 (clautolisp.autolisp-host:host-entlast mock)))))
             (g10 (mock e) (%ct-group (clautolisp.autolisp-host:host-entget mock e) 10)))
      ;; value 2: equal spacing of 2 from the base line
      (let* ((mock (make-cador)) (s (stack mock)))
        (clautolisp.autolisp-host:host-command
         mock (list* "._dimspace" (first s) (second s) (third s) '("" "2")))
        (is (y~ (g10 mock (first s)) 3.0d0))
        (is (y~ (g10 mock (second s)) 5.0d0))
        (is (y~ (g10 mock (third s)) 7.0d0)))
      ;; value 0: all aligned onto the base line
      (let* ((mock (make-cador)) (s (stack mock)))
        (clautolisp.autolisp-host:host-command
         mock (list* "._dimspace" (first s) (second s) (third s) '("" "0")))
        (is (y~ (g10 mock (first s)) 3.0d0))
        (is (y~ (g10 mock (second s)) 3.0d0))
        (is (y~ (g10 mock (third s)) 3.0d0)))
      ;; Auto: twice the text height (2*DIMTXT*DIMSCALE) from the base line
      (let* ((mock (make-cador)) (s (stack mock))
             (gap (* 2.0d0 (clautolisp.cador::%dim-text-height mock))))
        (clautolisp.autolisp-host:host-command
         mock (list* "._dimspace" (first s) (second s) (third s) '("" "_Auto")))
        (is (y~ (g10 mock (first s)) 3.0d0))
        (is (y~ (g10 mock (second s)) (+ 3.0d0 gap)))
        (is (y~ (g10 mock (third s)) (+ 3.0d0 (* 2.0d0 gap))))))))

(test command-dimjogline-adds-a-jog
  ;; DIMJOGLINE adds the "value not to scale" jog to a linear dimension's block
  ;; WITHOUT changing the dimension's own entget (AutoCAD 2022, probe-dimjogline:
  ;; entget unchanged, the block gains the jog geometry). The zigzag shape is the
  ;; vendor one (probe-dimjogline 20261222T095915Z): a 3-segment "Z" with the peak and
  ;; trough at +/-0.75*H off the dimension line (H the text height).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let* ((ename (clautolisp.autolisp-host:host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ename)))
           (block (clautolisp.cador::%entity-group-value entity 2))
           (before (length (clautolisp.drawing:block-entities
                            (clautolisp.cador::cador-active-drawing mock) block)))
           (ed0 (clautolisp.autolisp-host:host-entget mock ename)))
      (clautolisp.autolisp-host:host-command mock (list "._dimjogline" ename "5,3"))
      (let* ((members (clautolisp.drawing:block-entities
                       (clautolisp.cador::cador-active-drawing mock) block))
             (after (length members))
             (h (clautolisp.cador::%dim-text-height mock))
             (jog (last members 3))                         ; the 3 appended zigzag legs
             (ys (append (mapcar (lambda (e) (second (clautolisp.cador::%entity-group-value e 10))) jog)
                         (mapcar (lambda (e) (second (clautolisp.cador::%entity-group-value e 11))) jog)))
            (ed1 (clautolisp.autolisp-host:host-entget mock ename)))
        ;; the block gained the jog members (a 3-segment zigzag)
        (is (= after (+ before 3)))
        ;; the zigzag reaches +/-0.75*H off the dimension line (y = 3), the vendor shape
        (is (< (abs (- (reduce #'max ys) (+ 3.0d0 (* 0.75d0 h)))) 1d-6))
        (is (< (abs (- (reduce #'min ys) (- 3.0d0 (* 0.75d0 h)))) 1d-6))
        ;; the dimension's own entget is unchanged (the jog is block-only): the same
        ;; group-code sequence and unchanged defining groups. (String values are
        ;; AUTOLISP-STRING wrappers, compared via autolisp-string-value; the group
        ;; codes are plain integers, compared with cl:equal.)
        (is (cl:equal (mapcar #'car ed0) (mapcar #'car ed1)))
        (is (string= (autolisp-string-value (%ct-group ed0 2))
                     (autolisp-string-value (%ct-group ed1 2))))
        (is (cl:equalp (%ct-group ed0 10) (%ct-group ed1 10)))
        (is (cl:equalp (%ct-group ed0 11) (%ct-group ed1 11)))
        (is (= (%ct-group ed0 70) (%ct-group ed1 70)))))))

(test command-dimbreak-cuts-the-dimension-line
  ;; DIMBREAK Manual between (4,3)-(6,3) splits the dimension line (y=3) into two
  ;; pieces with a gap, leaving the two extension lines intact -- matching AutoCAD
  ;; 2022 (probe-dimbreak Manual: the crossed line is split at the two picked points,
  ;; members 9->10). Remove rebuilds the dimension's lines clean (cador keeps no
  ;; associative break record). A crossing object then cuts a gap of its own.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let* ((ename (clautolisp.autolisp-host:host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ename)))
           (block (clautolisp.cador::%entity-group-value entity 2)))
      (flet ((lines ()
               (mapcar (lambda (m) (list (clautolisp.cador::%entity-group-value m 10)
                                         (clautolisp.cador::%entity-group-value m 11)))
                       (clautolisp.cador::%dim-block-line-members mock block)))
             (has-pt (ls x y)
               (some (lambda (l)
                       (some (lambda (pt)
                               (and (consp pt)
                                    (< (abs (- (first pt) x)) 1d-6)
                                    (< (abs (- (second pt) y)) 1d-6)))
                             l))
                     ls)))
        (let ((n0 (length (lines))))
          ;; Manual break: the dim line splits into two with a gap at (4,3)-(6,3)
          (clautolisp.autolisp-host:host-command
           mock (list "._dimbreak" ename "_Manual" "4,3" "6,3"))
          (let ((ls (lines)))
            (is (= (length ls) (1+ n0)))
            (is (not (null (has-pt ls 4.0d0 3.0d0))))
            (is (not (null (has-pt ls 6.0d0 3.0d0)))))
          ;; Remove: rebuild clean -- back to the original line-member count
          (clautolisp.autolisp-host:host-command
           mock (list "._dimbreak" ename "_Remove"))
          (is (= (length (lines)) n0))
          ;; a crossing object cuts a gap of its own (member count rises again)
          (clautolisp.autolisp-host:host-command mock '("._line" "5,-1" "5,6" ""))
          (let ((lineobj (clautolisp.autolisp-host:host-entlast mock)))
            (clautolisp.autolisp-host:host-command
             mock (list "._dimbreak" ename lineobj ""))
            (is (> (length (lines)) n0))))))))

(test command-diminspect-adds-an-inspection-frame
  ;; DIMINSPECT Add draws an inspection frame (label | value | rate) around the
  ;; dimension's text as block geometry, WITHOUT changing the dimension's own entget;
  ;; Remove rebuilds the dimension's lines clean. DIMINSPECT is a dialog command in
  ;; the vendors (even -DIMINSPECT will not run headless -- probe-diminspect), so the
  ;; exact frame geometry is SPEC-UNCERTAIN; this checks the cador contract: block
  ;; geometry added, entget untouched, Remove reverts the member count.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let* ((ename (clautolisp.autolisp-host:host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ename)))
           (block (clautolisp.cador::%entity-group-value entity 2))
           (ed0 (clautolisp.autolisp-host:host-entget mock ename)))
      (flet ((members ()
               (clautolisp.drawing:block-entities
                (clautolisp.cador::cador-active-drawing mock) block)))
        (let ((n0 (length (members))))
          ;; Add a Round inspection frame with label ABC and rate 50
          (clautolisp.autolisp-host:host-command
           mock (list "._diminspect" ename "_Add" "_Round" "ABC" "50"))
          (let ((ed1 (clautolisp.autolisp-host:host-entget mock ename)))
            ;; block grew (frame + dividers + arcs + label + rate texts)
            (is (> (length (members)) n0))
            ;; the dimension's own entget is unchanged (frame is block-only)
            (is (cl:equal (mapcar #'car ed0) (mapcar #'car ed1)))
            ;; the label text ABC and the rate "50%" are present as members
            (let ((texts (remove-if-not
                          (lambda (m) (eq (clautolisp.cador::entity-handle-kind m) :mtext))
                          (members))))
              (flet ((has-text (want)
                       (some (lambda (m)
                               (let ((s (clautolisp.cador::%entity-group-value m 1)))
                                 (and (stringp s) (string= s want))))
                             texts)))
                (is (not (null (has-text "ABC"))))
                (is (not (null (has-text "50%")))))))
          ;; Remove: rebuild clean -- back to the original member count
          (clautolisp.autolisp-host:host-command
           mock (list "._diminspect" ename "_Remove"))
          (is (= (length (members)) n0)))))))

(test command-qdim-chains-continuous-dimensions
  ;; QDIM Continuous over two end-to-end horizontal lines ((0,0)-(10,0) and
  ;; (10,0)-(25,0)) extracts the stations 0, 10, 25 and builds a chain of two
  ;; continuous linear dimensions measuring 10 and 15 at the dimension-line position
  ;; -- matching AutoCAD 2022 (probe-qdim: two rotated-linear dimensions, 42 = 10 then
  ;; 15, extension origins the consecutive stations).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
      (let ((l2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock (list "._qdim" l1 l2 "" "0,5"))
        (let* ((dims (remove-if-not
                      (lambda (e) (eq (clautolisp.cador::entity-handle-kind e) :dimension))
                      (clautolisp.cador::%selectable-entities mock)))
               (meas (sort (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 42))
                                   dims)
                           #'<)))
          ;; two continuous dimensions measuring 10 and 15
          (is (= (length dims) 2))
          (is (< (abs (- (first meas) 10.0d0)) 1d-6))
          (is (< (abs (- (second meas) 15.0d0)) 1d-6)))))))

(defun %ct-qdim-dims (mock)
  "The DIMENSION entities currently live in MOCK's main space."
  (remove-if-not (lambda (e) (eq (clautolisp.cador::entity-handle-kind e) :dimension))
                 (clautolisp.cador::%selectable-entities mock)))

(defun %ct-qdim-measurements (mock)
  "The group-42 measurements of MOCK's DIMENSION entities, ascending."
  (sort (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 42))
                (%ct-qdim-dims mock))
        #'<))

(test command-qdim-baseline-stacks-from-first-station
  ;; QDIM Baseline over the two lines (stations 0, 10, 25): one linear dimension from
  ;; the first station to each later one -> two dimensions measuring 10 and 25. The
  ;; count (N-1) and measurements are the vendor-standard QDIM Baseline contract; the
  ;; exact dimension-line stacking is SPEC-UNCERTAIN (probe-qdim _Baseline case staged).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
      (let ((l2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock (list "._qdim" l1 l2 "" "_Baseline" "0,5"))
        (let ((meas (%ct-qdim-measurements mock)))
          (is (= (length (%ct-qdim-dims mock)) 2))
          (is (< (abs (- (first meas) 10.0d0)) 1d-6))
          (is (< (abs (- (second meas) 25.0d0)) 1d-6)))))))

(defun %ct-qdim-dim-rows (mock)
  "Per DIMENSION: (MEASUREMENT DIMLINE-Y X13 X14), sorted by measurement ascending.
DIMLINE-Y is group-10's y (the dimension-line midpoint height = the offset); X13/X14 are
the extension-line origins' x (the paired stations)."
  (sort (mapcar (lambda (e)
                  (list (clautolisp.cador::%entity-group-value e 42)
                        (second (clautolisp.cador::%entity-group-value e 10))
                        (first (clautolisp.cador::%entity-group-value e 13))
                        (first (clautolisp.cador::%entity-group-value e 14))))
                (%ct-qdim-dims mock))
        #'< :key #'first))

(test command-qdim-staggered-nests-centre-outward-4-stations
  ;; QDIM Staggered over three end-to-end lines (stations 0,10,25,40): floor(4/2)=2 nested
  ;; linear dimensions -- the central pair (10,25) measuring 15 at the base offset y=5, and
  ;; the outer pair (0,40) measuring 40 one DIMDLI (3.75) further out at y=8.75. Vendor:
  ;; AutoCAD 2022 (QDIM _Staggered, 2026-12-25), DIMDLI default 3.75.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
      (let ((l2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock '("._line" "25,0" "40,0" ""))
        (let ((l3 (clautolisp.autolisp-host:host-entlast mock)))
          (clautolisp.autolisp-host:host-command mock (list "._qdim" l1 l2 l3 "" "_Staggered" "0,5"))
          ;; the dimension lines step one DIMDLI*DIMSCALE apart from the base (y=5); cador's
          ;; active template sets DIMDLI (0.38 here) -- the rule is base + i*step, i=0 innermost.
          (let ((rows (%ct-qdim-dim-rows mock))
                (step (* (clautolisp.cador::%dim-var mock "DIMDLI" 3.75d0)
                         (clautolisp.cador::%dim-scale mock))))
            (is (= (length rows) 2))
            (destructuring-bind (meas y x13 x14) (first rows)          ; inner pair (central)
              (is (< (abs (- meas 15.0d0)) 1d-6))
              (is (< (abs (- y 5.0d0)) 1d-6))                          ; i=0 -> base
              (is (< (abs (- (min x13 x14) 10.0d0)) 1d-6))
              (is (< (abs (- (max x13 x14) 25.0d0)) 1d-6)))
            (destructuring-bind (meas y x13 x14) (second rows)         ; outer pair (full extent)
              (is (< (abs (- meas 40.0d0)) 1d-6))
              (is (< (abs (- y (+ 5.0d0 step))) 1d-6))                 ; i=1 -> base + DIMDLI
              (is (< (abs (- (min x13 x14) 0.0d0)) 1d-6))
              (is (< (abs (- (max x13 x14) 40.0d0)) 1d-6)))))))))

(test command-qdim-staggered-nests-three-levels-6-stations
  ;; QDIM Staggered over five end-to-end lines (stations 0,10,25,40,60,85): floor(6/2)=3
  ;; nested dimensions -- (25,40) meas 15 @y5, (10,60) meas 50 @y8.75, (0,85) meas 85 @y12.5
  ;; (DIMDLI step 3.75, centre-outward). Vendor: AutoCAD 2022 (QDIM _Staggered, 2026-12-25).
  (let ((mock (make-cador)) (prev "0,0") (enames '()))
    (dolist (x '("10,0" "25,0" "40,0" "60,0" "85,0"))
      (clautolisp.autolisp-host:host-command mock (list "._line" prev x ""))
      (push (clautolisp.autolisp-host:host-entlast mock) enames)
      (setq prev x))
    (progn
      (clautolisp.autolisp-host:host-command
       mock (append '("._qdim") (nreverse enames) (list "" "_Staggered" "0,5")))
      (let ((rows (%ct-qdim-dim-rows mock))
            (step (* (clautolisp.cador::%dim-var mock "DIMDLI" 3.75d0)
                     (clautolisp.cador::%dim-scale mock))))
        (is (= (length rows) 3))
        (destructuring-bind (meas y x13 x14) (first rows)              ; inner (25,40), i=0
          (is (< (abs (- meas 15.0d0)) 1d-6)) (is (< (abs (- y 5.0d0)) 1d-6))
          (is (< (abs (- (min x13 x14) 25.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 40.0d0)) 1d-6)))
        (destructuring-bind (meas y x13 x14) (second rows)             ; mid (10,60), i=1
          (is (< (abs (- meas 50.0d0)) 1d-6)) (is (< (abs (- y (+ 5.0d0 step))) 1d-6))
          (is (< (abs (- (min x13 x14) 10.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 60.0d0)) 1d-6)))
        (destructuring-bind (meas y x13 x14) (third rows)              ; outer (0,85), i=2
          (is (< (abs (- meas 85.0d0)) 1d-6)) (is (< (abs (- y (+ 5.0d0 (* 2.0d0 step)))) 1d-6))
          (is (< (abs (- (min x13 x14) 0.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 85.0d0)) 1d-6)))))))

(test command-qdim-edit-remove-drops-the-nearest-station
  ;; QDIM Edit, Remove sub-mode (the default): over three end-to-end lines (stations
  ;; 0,10,25,40), a remove pick near x=10 drops that station, eXit returns to dimensioning,
  ;; and Continuous dimensions the surviving 0,25,40 -> two dims (0,25) meas 25 and (25,40)
  ;; meas 15, both at the Continuous level y=5. Mirrors clicking an X mark to prune a point.
  (let ((mock (make-cador)) (prev "0,0") (enames '()))
    (dolist (x '("10,0" "25,0" "40,0"))
      (clautolisp.autolisp-host:host-command mock (list "._line" prev x ""))
      (push (clautolisp.autolisp-host:host-entlast mock) enames)
      (setq prev x))
    (clautolisp.autolisp-host:host-command
     mock (append '("._qdim") (nreverse enames) (list "" "_Edit" "10,0" "_eXit" "_Continuous" "0,5")))
    (let ((rows (%ct-qdim-dim-rows mock)))
      (is (= (length rows) 2))
      (destructuring-bind (meas y x13 x14) (first rows)               ; (25,40) meas 15
        (is (< (abs (- meas 15.0d0)) 1d-6)) (is (< (abs (- y 5.0d0)) 1d-6))
        (is (< (abs (- (min x13 x14) 25.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 40.0d0)) 1d-6)))
      (destructuring-bind (meas y x13 x14) (second rows)              ; (0,25) meas 25
        (is (< (abs (- meas 25.0d0)) 1d-6)) (is (< (abs (- y 5.0d0)) 1d-6))
        (is (< (abs (- (min x13 x14) 0.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 25.0d0)) 1d-6))))))

(test command-qdim-edit-add-inserts-a-new-station
  ;; QDIM Edit with Add: over one line (stations 0,10), switch to Add sub-mode and pick
  ;; (25,0) as a new dimension point, eXit, Continuous -> stations 0,10,25 give two dims
  ;; (0,10) meas 10 and (10,25) meas 15 at y=5. Mirrors adding a dimension point.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command
       mock (list "._qdim" l1 "" "_Edit" "_Add" "25,0" "_eXit" "_Continuous" "0,5"))
      (let ((rows (%ct-qdim-dim-rows mock)))
        (is (= (length rows) 2))
        (destructuring-bind (meas y x13 x14) (first rows)             ; (0,10) meas 10
          (is (< (abs (- meas 10.0d0)) 1d-6)) (is (< (abs (- y 5.0d0)) 1d-6))
          (is (< (abs (- (min x13 x14) 0.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 10.0d0)) 1d-6)))
        (destructuring-bind (meas y x13 x14) (second rows)            ; (10,25) meas 15
          (is (< (abs (- meas 15.0d0)) 1d-6)) (is (< (abs (- y 5.0d0)) 1d-6))
          (is (< (abs (- (min x13 x14) 10.0d0)) 1d-6)) (is (< (abs (- (max x13 x14) 25.0d0)) 1d-6)))))))

(test command-qdim-ordinate-marks-each-station
  ;; QDIM Ordinate over the two lines (stations 0, 10, 25): an ordinate dimension at
  ;; each station reading its X coordinate -> three ordinate dimensions 0, 10, 25.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
      (let ((l2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock (list "._qdim" l1 l2 "" "_Ordinate" "0,5"))
        (let ((dims (%ct-qdim-dims mock)) (meas (%ct-qdim-measurements mock)))
          (is (= (length dims) 3))
          ;; each an ordinate dimension (group-70 type bits = 6)
          (is (every (lambda (e) (= 6 (logand (clautolisp.cador::%entity-group-value e 70) 7))) dims))
          (is (< (abs (- (first meas) 0.0d0)) 1d-6))
          (is (< (abs (- (second meas) 10.0d0)) 1d-6))
          (is (< (abs (- (third meas) 25.0d0)) 1d-6)))))))

(test command-qdim-datumpoint-offsets-the-ordinate-measurements
  ;; QDIM datumPoint sets the ordinate origin: the series then measures each station
  ;; RELATIVE to it. Stations 0/10/25 with datumPoint (5,0) -> three X-datum ordinate
  ;; dimensions measuring -5, 5, 20 (station.x - 5). Vendor: AutoCAD 2022 (probe-qdim
  ;; 20261222T103418Z, _datumPoint (0,0) then _Ordinate gave 0/10/25).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
      (let ((l2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command
         mock (list "._qdim" l1 l2 "" "_datumPoint" "5,0" "_Ordinate" "0,5"))
        (let ((dims (%ct-qdim-dims mock)) (meas (%ct-qdim-measurements mock)))
          (is (= (length dims) 3))
          (is (every (lambda (e) (= 6 (logand (clautolisp.cador::%entity-group-value e 70) 7))) dims))
          (is (< (abs (- (first meas) -5.0d0)) 1d-6))
          (is (< (abs (- (second meas) 5.0d0)) 1d-6))
          (is (< (abs (- (third meas) 20.0d0)) 1d-6)))))))

(test command-qdim-settings-keyword-is-consumed-and-the-series-still-runs
  ;; QDIM seTtings sets the associative snap priority (Endpoint / Intersection); cador
  ;; snaps to endpoints, so the keyword + its priority argument are consumed and the
  ;; series still runs. seTtings Endpoint then the default Continuous over stations
  ;; 0/10/25 -> two continuous dimensions measuring 10 and 15.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._line" "10,0" "25,0" ""))
      (let ((l2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command
         mock (list "._qdim" l1 l2 "" "_seTtings" "_Endpoint" "0,5"))
        (let ((meas (%ct-qdim-measurements mock)))
          (is (= (length (%ct-qdim-dims mock)) 2))
          (is (< (abs (- (first meas) 10.0d0)) 1d-6))
          (is (< (abs (- (second meas) 15.0d0)) 1d-6)))))))

(test command-qdim-radius-dimensions-each-circle
  ;; QDIM Radius over two circles (r 5 and r 3): one radius dimension per circle,
  ;; measuring 5 and 3.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (let ((c1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._circle" "20,0" "3"))
      (let ((c2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock (list "._qdim" c1 c2 "" "_Radius" "10,10"))
        (let ((dims (%ct-qdim-dims mock)) (meas (%ct-qdim-measurements mock)))
          (is (= (length dims) 2))
          ;; radius dimensions (group-70 type bits = 4)
          (is (every (lambda (e) (= 4 (logand (clautolisp.cador::%entity-group-value e 70) 7))) dims))
          (is (< (abs (- (first meas) 3.0d0)) 1d-6))
          (is (< (abs (- (second meas) 5.0d0)) 1d-6)))))))

(test command-qdim-diameter-dimensions-each-circle
  ;; QDIM Diameter over two circles (r 5 and r 3): one diameter dimension per circle,
  ;; measuring 10 and 6.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (let ((c1 (clautolisp.autolisp-host:host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._circle" "20,0" "3"))
      (let ((c2 (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock (list "._qdim" c1 c2 "" "_Diameter" "10,10"))
        (let ((dims (%ct-qdim-dims mock)) (meas (%ct-qdim-measurements mock)))
          (is (= (length dims) 2))
          ;; diameter dimensions (group-70 type bits = 3)
          (is (every (lambda (e) (= 3 (logand (clautolisp.cador::%entity-group-value e 70) 7))) dims))
          (is (< (abs (- (first meas) 6.0d0)) 1d-6))
          (is (< (abs (- (second meas) 10.0d0)) 1d-6)))))))

;;; --- DIM: the general interactive dimensioning command ----------------------

(test command-dim-infers-a-linear-dimension-from-a-line
  ;; DIM, the general dimensioning command, INFERS the type from the pick. Picking a
  ;; LINE (0,0)-(10,0) at (5,0) then a placement (5,3) above the midpoint -> a
  ;; horizontal linear DIMENSION (type bits 0) measuring the X extent, 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "5,3" ""))
    (is (equal '("LINE" "DIMENSION") (%ct-types mock)))
    (let ((data (%ct-last-data mock)))
      (is (= 0 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-infers-a-diameter-from-a-circle
  ;; DIM on a CIRCLE defaults to a diameter dimension. Circle (0,0) r5, pick (5,0),
  ;; placement (10,0) -> a diameter DIMENSION (type bits 3) measuring 2R = 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "10,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 3 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-infers-a-radius-from-an-arc
  ;; DIM on an ARC defaults to a radius dimension. Quarter arc centre (0,0) r10
  ;; through (10,0),(7.07,7.07),(0,10); pick (10,0), placement (20,20) -> a radius
  ;; DIMENSION (type bits 4) measuring R = 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "10,0" "20,20" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 4 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-3)))))

(test command-dim-from-two-points-makes-a-linear
  ;; DIM with a point in EMPTY space takes it as the first extension-line origin,
  ;; then the second origin, then the placement -> a linear DIMENSION (as DIMLINEAR).
  ;; (0,0),(10,0),placement (5,3) -> horizontal, measuring 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dim" "0,0" "10,0" "5,3" ""))
    (is (equal '("DIMENSION") (%ct-types mock)))
    (let ((data (%ct-last-data mock)))
      (is (= 0 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-loops-over-several-objects
  ;; ONE DIM invocation dimensions MANY objects: two lines, each picked then placed,
  ;; in a single call -> two linear dimensions (measuring 10 and 4).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,20" "4,20" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "5,3" "2,20" "2,23" ""))
    (let ((dims (%ct-qdim-dims mock)))
      (is (= 2 (length dims)))
      (let ((meas (sort (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 42)) dims) #'<)))
        (is (< (abs (- (first meas) 4.0d0)) 1d-6))
        (is (< (abs (- (second meas) 10.0d0)) 1d-6))))))

(test command-dim-continue-keyword-delegates-to-dimcontinue
  ;; DIM's Continue option delegates to DIMCONTINUE and the loop carries on. A base
  ;; linear dimension (0,0)-(10,0) at (5,3), then "_Continue" (15,0) (20,0) -> base +
  ;; two continued linear dimensions, measuring 10, 5, 5.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._dim" "0,0" "10,0" "5,3" "_Continue" "15,0" "20,0" ""))
    (let ((dims (%ct-qdim-dims mock)))
      (is (= 3 (length dims)))
      (is (every (lambda (e) (= 0 (logand (clautolisp.cador::%entity-group-value e 70) 7))) dims))
      (is (equal '(5.0d0 5.0d0 10.0d0)
                 (sort (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 42)) dims) #'<))))))

;;; --- DIM slice 2: per-object type-override sub-keywords ---------------------

(test command-dim-circle-radius-keyword-overrides-the-default
  ;; DIM on a circle defaults to Diameter; a Radius keyword before the placement
  ;; overrides to a radius dimension. Circle (0,0) r5, pick (5,0), _Radius, place
  ;; (10,0) -> a radius DIMENSION (type bits 4) measuring R = 5.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "_Radius" "10,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 4 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 5.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-arc-diameter-keyword-overrides-the-default
  ;; DIM on an arc defaults to Radius; a Diameter keyword overrides. Quarter arc r10,
  ;; pick (10,0), _Diameter, place (20,20) -> a diameter DIMENSION (type bits 3)
  ;; measuring 2R = 20.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "10,0" "_Diameter" "20,20" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 3 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 20.0d0 (%ct-group data 42))) 1d-3)))))

(test command-dim-arc-length-keyword-makes-an-arc-length-dimension
  ;; DIM on an arc with the arc Length keyword makes an arc-length dimension. Quarter
  ;; arc r10 (length 10*pi/2 = 15.708), pick (10,0), _Length, place (20,20) -> an
  ;; arc-length DIMENSION (type bits 5).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "10,0" "_Length" "20,20" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 5 (logand (%ct-group data 70) 7)))
      (is (< (abs (- (* 10.0d0 (/ pi 2.0d0)) (%ct-group data 42))) 1d-3)))))

(test command-dim-line-aligned-keyword-makes-an-aligned-dimension
  ;; DIM on a line with the Aligned keyword makes an aligned dimension instead of the
  ;; default horizontal / vertical linear. A sloped line (0,0)-(6,8) (length 10), pick
  ;; (3,4), _Aligned, place (7,1) -> an aligned DIMENSION (type bits 1) measuring 10.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "6,8" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "3,4" "_Aligned" "7,1" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 1 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-text-keyword-overrides-the-measurement-text
  ;; DIM accepts a Text <string> override at its placement prompt (the BricsCAD
  ;; [Angle/Text] option), applied through the DIMEDIT New machinery: circle (0,0) r5,
  ;; pick (5,0), _Text "R<>mm", place (10,0) -> the dimension's user text (group 1) is
  ;; the override string.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "_Text" "R<>mm" "10,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 3 (logand (%ct-group data 70) 7)))        ; default Diameter
      (is (string= "R<>mm" (autolisp-string-value (%ct-group data 1)))))))

(test command-dim-angle-keyword-rotates-the-dimension-text
  ;; DIM accepts an Angle <deg> override (the other BricsCAD placement option), applied
  ;; through the DIMEDIT Rotate machinery: circle (0,0) r5, pick (5,0), _Angle 45,
  ;; place (10,0) -> the text rotation (group 53, radians) is 45 degrees = pi/4.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dim" "5,0" "_Angle" "45" "10,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (< (abs (- (/ pi 4.0d0) (%ct-group data 53))) 1d-6)))))

(test command-dim-undo-erases-the-last-dimension
  ;; DIM Undo erases the last dimension this invocation created. Two circles, a
  ;; (diameter) dimension on each, then _Undo -> only the first dimension survives.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "20,0" "5"))
    (clautolisp.autolisp-host:host-command
     mock '("._dim" "5,0" "10,0" "25,0" "30,0" "_Undo" ""))
    (is (= 1 (length (%ct-qdim-dims mock))))))

(test command-dimension-builders-honour-dimlayer
  ;; DIMLAYER redirects EVERY new dimension, not only DIM's: with it set, a plain
  ;; DIMLINEAR places its dimension on that layer. The default "use current" leaves
  ;; dimensions on CLAYER (the other tests, which never set DIMLAYER, stay green).
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-set-sysvar mock "DIMLAYER" "ANNOT")
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let ((data (%ct-last-data mock)))
      (is (string= "ANNOT" (autolisp-string-value (%ct-group data 8)))))))

(test command-dim-layer-places-dimensions-on-the-dimlayer
  ;; DIM Layer <name> sets DIMLAYER (creating the layer); every dimension builder reads
  ;; it, so the dimension then built carries that layer (group 8). Circle (0,0) r5,
  ;; _Layer "DIMS", pick (5,0), place (10,0) -> the dimension's layer is "DIMS".
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command
     mock '("._dim" "_Layer" "DIMS" "5,0" "10,0" ""))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMS" (autolisp-string-value (%ct-group data 8))))
      (is (string= "DIMS" (clautolisp.cador::%sysvar-value mock "DIMLAYER" nil))))))

(test command-dim-align-puts-dimensions-on-the-base-line
  ;; DIM aliGn aligns the selected dimensions onto the base dimension's line (DIMSPACE
  ;; with spacing 0). Three stacked horizontal DIMLINEARs at y = 3, 6, 10; aliGn with
  ;; the lowest as the base -> all three dimension lines at y = 3.
  (flet ((y~ (g y) (and (consp g) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((b (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,6"))
        (let ((d2 (clautolisp.autolisp-host:host-entlast mock)))
          (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,10"))
          (let ((d3 (clautolisp.autolisp-host:host-entlast mock)))
            (clautolisp.autolisp-host:host-command
             mock (list* "._dim" "_aLign" b d2 d3 '("")))
            (flet ((g10 (e) (%ct-group (clautolisp.autolisp-host:host-entget mock e) 10)))
              (is (y~ (g10 b) 3.0d0))
              (is (y~ (g10 d2) 3.0d0))
              (is (y~ (g10 d3) 3.0d0)))))))))

(test command-dim-distribute-spaces-dimensions-by-an-offset
  ;; DIM Distribute with an Offset value stacks the selected dimensions outward from
  ;; the base (DIMSPACE). Three stacked horizontal DIMLINEARs at y = 3, 6, 10;
  ;; Distribute 2 with the lowest as base -> base 3, the others at 5 and 7.
  (flet ((y~ (g y) (and (consp g) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((b (clautolisp.autolisp-host:host-entlast mock)))
        (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,6"))
        (let ((d2 (clautolisp.autolisp-host:host-entlast mock)))
          (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,10"))
          (let ((d3 (clautolisp.autolisp-host:host-entlast mock)))
            (clautolisp.autolisp-host:host-command
             mock (list* "._dim" "_Distribute" b d2 d3 '("" "2")))
            (flet ((g10 (e) (%ct-group (clautolisp.autolisp-host:host-entget mock e) 10)))
              (is (y~ (g10 b) 3.0d0))
              (is (y~ (g10 d2) 5.0d0))
              (is (y~ (g10 d3) 7.0d0)))))))))

(test command-dim-line-horizontal-keyword-forces-a-horizontal-dimension
  ;; DIM on a sloped line (0,0)-(6,8) with the Horizontal keyword forces a horizontal
  ;; linear dimension measuring the X extent (6), regardless of the placement point.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "6,8" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "3,4" "_Horizontal" "3,12" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 0 (logand (%ct-group data 70) 7)))          ; rotated/linear base type
      (is (< (abs (- 6.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-line-vertical-keyword-forces-a-vertical-dimension
  ;; DIM line (0,0)-(6,8) with Vertical forces a vertical linear dimension measuring
  ;; the Y extent (8).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "6,8" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "3,4" "_Vertical" "12,4" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 0 (logand (%ct-group data 70) 7)))
      (is (< (abs (- 8.0d0 (%ct-group data 42))) 1d-6)))))

(test command-dim-line-rotated-keyword-measures-the-projection
  ;; DIM line (0,0)-(6,8) with Rotated 30: the dimension line is forced to 30 degrees
  ;; and the measurement is the projection of the line onto it, 6*cos30 + 8*sin30 =
  ;; 9.196; the entget carries that rotation on group 50 (radians, mod pi).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "6,8" ""))
    (clautolisp.autolisp-host:host-command mock '("._dim" "3,4" "_Rotated" "30" "8,2" ""))
    (let ((data (%ct-last-data mock)))
      (is (= 0 (logand (%ct-group data 70) 7)))
      (is (< (abs (- (+ (* 6.0d0 (cos (/ pi 6.0d0))) (* 8.0d0 (sin (/ pi 6.0d0))))
                     (%ct-group data 42)))
             1d-6))
      (is (< (abs (- (/ pi 6.0d0) (%ct-group data 50))) 1d-6)))))

(test command-dim-arc-jogged-keyword-makes-a-jogged-radius
  ;; DIM on an arc with the Jogged keyword makes a jogged (foreshortened) radius
  ;; dimension (DIMJOGGED): pick, _Jogged, then the centre override, the dimension-line
  ;; location, and the jog. Quarter arc r10 at the origin; co (6,6), dl (14,0), jog
  ;; (10,3) -> a radius DIMENSION (type bits 4) measuring 10, group 13 the centre
  ;; override, group 15 the arc point.
  (flet ((pt~ (g x y) (and (consp g)
                           (< (abs (- (first g) x)) 1d-6) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command
       mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
      (clautolisp.autolisp-host:host-command
       mock '("._dim" "10,0" "_Jogged" "6,6" "14,0" "10,3" ""))
      (let ((data (%ct-last-data mock)))
        (is (= 4 (logand (%ct-group data 70) 7)))
        (is (< (abs (- 10.0d0 (%ct-group data 42))) 1d-6))
        (is (pt~ (%ct-group data 13) 6.0d0 6.0d0))
        (is (pt~ (%ct-group data 15) 10.0d0 0.0d0))))))

(test command-dimregen-recomputes-after-a-defining-point-moves
  ;; Associativity foundation (deferred-cadgui-dimension-associativity): a dimension
  ;; stores its defining geometry (extension origins 13 / 14) apart from its drawn
  ;; block. DIMLINEAR 0,0 -> 10,0 (line at 5,3) measures 10; move the second extension
  ;; origin (group 14) to 20,0 and DIMREGEN recomputes the measurement (group 42) to 20
  ;; and recentres the dimension-line midpoint (group 10) to 10,3.
  (flet ((pt~ (g x y) (and (consp g)
                           (< (abs (- (first g) x)) 1d-6) (< (abs (- (second g) y)) 1d-6))))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        (clautolisp.cador::%entity-set-group dim 14 (list 20.0d0 0.0d0 0.0d0))
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- 20.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        (is (pt~ (clautolisp.cador::%entity-group-value dim 10) 10.0d0 3.0d0))))))

(test command-dimregen-recomputes-a-linear-dimension-from-live-endpoints
  ;; Osnap back-resolution associativity (deferred-cadgui-dimension-associativity): a
  ;; DIMLINEAR whose extension origins were picked ON a line's two endpoints tracks that
  ;; line. Move the line (not the dimension's own defpoints) and DIMREGEN re-derives the
  ;; extension origins from the live line, recomputing the measurement: a 10-long line
  ;; whose far end moves to (16,0) makes the dimension read 16.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((line (clautolisp.cador::cador-find-entity-by-handle
                 mock (clautolisp.cador::ename->handle
                       (clautolisp.autolisp-host:host-entlast mock) 'entmod mock))))
      ;; the two picks coincide with the line's endpoints -> associated
      (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        ;; move the live line's far endpoint to (16,0)
        (clautolisp.cador::%entity-set-group line 11 (list 16.0d0 0.0d0 0.0d0))
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- 16.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))))))

(test command-dimregen-recomputes-an-ordinate-dimension-from-a-live-feature
  ;; Osnap back-resolution for ordinate: a DIMORDINATE whose feature point was picked on a
  ;; circle's centre tracks that circle. Move the circle and DIMREGEN re-derives the feature
  ;; from its live centre: an X-datum at centre (4,7) reads 4; move the centre to (9,7) -> 9.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "4,7" "2"))
    (let ((circle (clautolisp.cador::cador-find-entity-by-handle
                   mock (clautolisp.cador::ename->handle
                         (clautolisp.autolisp-host:host-entlast mock) 'entmod mock))))
      (clautolisp.autolisp-host:host-command mock '("._dimordinate" "4,7" "4,12"))  ; X-datum
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- 4.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        (clautolisp.cador::%entity-set-group circle 10 (list 9.0d0 7.0d0 0.0d0))
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- 9.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))))))

(test command-dimregen-recomputes-an-angular-dimension-from-live-rays
  ;; Osnap back-resolution for 3-point angular: rays picked on two lines' endpoints (vertex
  ;; at their shared start) track those lines. Two lines from the origin to (10,0) and (0,10)
  ;; give a 90 degree angle; move the first line's far end to (10,10) and DIMREGEN recomputes
  ;; the angle from the live rays -> 45 degrees.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((l1 (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.cador::ename->handle
                     (clautolisp.autolisp-host:host-entlast mock) 'entmod mock))))
      (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
      (clautolisp.autolisp-host:host-command mock '("._dimangular" "0,0" "10,0" "0,10" "5,5"))
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- 90.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-3))
        (clautolisp.cador::%entity-set-group l1 11 (list 10.0d0 10.0d0 0.0d0))  ; ray1 -> 45 deg
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- 45.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-3))))))

(test command-scale-auto-recomputes-an-associated-dimension
  ;; Automatic recompute on object transform (deferred-cadgui-dimension-associativity): a
  ;; transform command (here SCALE) runs the object-modified hook, so an associated dimension
  ;; recomputes WITHOUT an explicit DIMREGEN. DIMLINEAR on a 10-long line, then scale only the
  ;; line x2 about the origin -> the dimension reads 20 on its own.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock)))
          (ss (host-ssget mock '((0 . "LINE")) :mode "X")))   ; the line only, not the dimension
      (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      (clautolisp.autolisp-host:host-command mock (list "._scale" ss "" "0,0" "2"))
      ;; no %cmd-dimregen here: the SCALE command's object-modified hook recomputed it
      (is (< (abs (- 20.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test command-scale-auto-recomputes-a-radius-dimension-via-post-commit-flush
  ;; deferred-cadgui-dimension-associativity-followups item 1: the radius / diameter / arc
  ;; families (associated whole-object via :defining) now auto-recompute on a transform too,
  ;; because the object-modified hook runs from a POST-COMMIT flush
  ;; (with-deferred-object-modifications wraps host-command), where their destructive *D block
  ;; rebuild is a standalone operation and no longer corrupts the dimension mid-transform.
  ;; Scaling the circle x2 makes the DIMRADIUS read 10 on its own -- no explicit DIMREGEN.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))   ; pick on circle
    (let ((dim (first (clautolisp.cador::%all-dimensions mock)))
          (ss (host-ssget mock '((0 . "CIRCLE")) :mode "X")))   ; the circle only
      (is (< (abs (- 5.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      (clautolisp.autolisp-host:host-command mock (list "._scale" ss "" "0,0" "2"))
      ;; no %cmd-dimregen here: the SCALE command's post-commit flush recomputed it -> 10
      (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test entmod-auto-recomputes-an-associated-dimension-post-commit
  ;; deferred-cadgui-dimension-associativity-followups item 1 (entmod path): host-entmod now
  ;; notes the modified object and the associative-dimension regen runs from a post-commit
  ;; flush (host-entmod's own with-deferred-object-modifications region), after modify-entity
  ;; has committed. entmod the circle's radius group (40) 5 -> 8 and the DIMRADIUS follows to 8
  ;; without an explicit DIMREGEN.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (let* ((cen (clautolisp.autolisp-host:host-entlast mock))   ; the circle, captured now
           (data (clautolisp.autolisp-host:host-entget mock cen nil))
           (modified (append (remove-if (lambda (p) (and (consp p) (eql (car p) 40))) data)
                             (list (cons 40 8.0d0)))))
      (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- 5.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        (clautolisp.autolisp-host:host-entmod mock modified)
        (is (< (abs (- 8.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))))))

(test dimension-association-persists-across-dxf-save-and-reopen
  ;; Persistence (deferred-cadgui-dimension-associativity item a): an associative dimension
  ;; mirrors its association onto its entity as CLAL_DIMASSOC XData, which rides DXF / DWG
  ;; serialisation; on open %dim-restore-associations rebuilds the session map. End-to-end:
  ;; create a DIMLINEAR on a line, save to DXF, reopen, and the restored association still
  ;; drives auto-recompute -- scaling the live line x2 makes the dimension read 20.
  (let ((mock (make-cador))
        (path (namestring (merge-pathnames "clal-dimassoc-roundtrip.dxf"
                                           (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
           (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
           ;; the association is recorded in the session map before saving
           (is (plusp (hash-table-count (clautolisp.cador::cador-dimension-associations mock))))
           (clautolisp.cador::cador-save-drawing
            mock (clautolisp.cador::cador-active-drawing mock) path)
           ;; reopen the file as the active document -- a fresh session whose map starts empty
           (clautolisp.autolisp-host:host-open-startup-drawing mock path)
           (is (= 1 (length (clautolisp.cador::%all-dimensions mock))))
           ;; restored from the file's XData, not carried over in memory
           (is (plusp (hash-table-count (clautolisp.cador::cador-dimension-associations mock))))
           ;; and it still works: scale the live line x2 about the origin -> dimension reads 20
           (let ((ss (host-ssget mock '((0 . "LINE")) :mode "X")))
             (clautolisp.autolisp-host:host-command mock (list "._scale" ss "" "0,0" "2"))
             (is (< (abs (- 20.0d0 (clautolisp.cador::%entity-group-value
                                    (first (clautolisp.cador::%all-dimensions mock)) 42)))
                    1d-9))))
      (ignore-errors (delete-file path)))))

(test dimension-association-xdata-pairs-round-trip
  ;; Unit round-trip of the serialiser / parser for both association shapes.
  (let ((defassoc (list :kind :radial :defining (list "1A")))
        (ptassoc (list :kind :linear
                       :point-refs (list (list 13 "2B" :line-start)
                                         (list 14 "2B" :line-end)))))
    (let ((r1 (clautolisp.cador::%dim-xdata-pairs->association
               (clautolisp.cador::%dim-association->xdata-pairs defassoc)))
          (r2 (clautolisp.cador::%dim-xdata-pairs->association
               (clautolisp.cador::%dim-association->xdata-pairs ptassoc))))
      (is (equal defassoc r1))
      (is (equal ptassoc r2)))))

(test command-dimregen-does-nothing-with-dimassoc-zero
  ;; DIMREGEN honours DIMASSOC: with DIMASSOC 0 (dimensions non-associative) it leaves
  ;; the stored measurement alone even after a defining point moves.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (clautolisp.cador::cador-set-sysvar mock "DIMASSOC" 0)
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (clautolisp.cador::%entity-set-group dim 14 (list 20.0d0 0.0d0 0.0d0))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test command-dim-update-regenerates-the-selected-dimension
  ;; DIM Update reapplies the current style by regenerating the selected dimensions,
  ;; independent of DIMASSOC (an explicit restyle). With DIMASSOC 0 -- so DIMREGEN would
  ;; skip -- moving an extension origin and running DIM Update on the dimension still
  ;; recomputes its measurement.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (clautolisp.cador::cador-set-sysvar mock "DIMASSOC" 0)
    (let ((dim (first (clautolisp.cador::%all-dimensions mock)))
          (ename (host-entlast mock)))
      (clautolisp.cador::%entity-set-group dim 14 (list 16.0d0 0.0d0 0.0d0))
      (clautolisp.autolisp-host:host-command mock (list "._dim" "_Update" ename ""))
      (is (< (abs (- 16.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test command-dimregen-reapplies-the-current-text-height-to-the-block
  ;; A style change plus DIMREGEN rebuilds the block with the new style: raise DIMTXT
  ;; and the regenerated measurement text member carries the new height (group 40).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (clautolisp.cador::cador-set-sysvar mock "DIMTXT" 1.0d0)
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (let ((mtext (clautolisp.cador::%dimension-mtext-member mock dim)))
        (is (not (null mtext)))
        (when mtext
          (is (< (abs (- 1.0d0 (clautolisp.cador::%entity-group-value mtext 40))) 1d-6)))))))

(test command-dimregen-recomputes-an-ordinate-dimension
  ;; DIMREGEN regenerates an ordinate dimension: an X-datum ordinate at feature (4,7)
  ;; (leader 4,12) measures x = 4; move the feature (group 13) to 9,7 and DIMREGEN
  ;; recomputes the coordinate to 9.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimordinate" "4,7" "4,12"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (is (< (abs (- 4.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      (clautolisp.cador::%entity-set-group dim 13 (list 9.0d0 7.0d0 0.0d0))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (is (< (abs (- 9.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test command-dimregen-recomputes-a-radius-dimension
  ;; DIMREGEN regenerates a NON-associative radius dimension from its own stored defpoints:
  ;; a circle r5 at the origin with a radius dimension measures 5; move the stored arc point
  ;; (group 15) to 8,0 and DIMREGEN recomputes the radius to 8. DIMASSOC 1 keeps the
  ;; dimension non-associative, so regen reads the stored defpoints, not the live circle
  ;; (the associative DIMASSOC 2 path is command-dimregen-recomputes-a-radius-from-live-circle).
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-set-sysvar mock "DIMASSOC" 1)
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (is (< (abs (- 5.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      (clautolisp.cador::%entity-set-group dim 15 (list 8.0d0 0.0d0 0.0d0))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (is (< (abs (- 8.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test command-dimregen-recomputes-a-radius-from-live-circle
  ;; True associativity (deferred-cadgui-dimension-associativity): a radius dimension
  ;; created with DIMASSOC 2 (the default) tracks the circle it was dimensioned on. Resize
  ;; the LIVE circle (not the dimension's own stored defpoints) and DIMREGEN recomputes the
  ;; measurement from the live circle -- r5 -> r8.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (let ((circle (clautolisp.cador::cador-find-entity-by-handle
                   mock (clautolisp.cador::ename->handle
                         (clautolisp.autolisp-host:host-entlast mock) 'entmod mock))))
      (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- 5.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        ;; grow the circle itself; the dimension's own group 10 / 15 are untouched
        (clautolisp.cador::%entity-set-group circle 40 8.0d0)
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- 8.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        ;; and if the defining circle is gone, regen falls back to the stored defpoints
        ;; (which the previous associative regen kept in step -> still 8)
        (clautolisp.cador::%erase-entity-and-run mock circle)
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- 8.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))))))

(test command-dimregen-recomputes-a-diameter-dimension
  ;; DIMREGEN regenerates a NON-associative diameter dimension from its stored defpoints: a
  ;; circle r5 measures diameter 10; move the two stored diameter end points (groups 10 and
  ;; 15) to +/-8,0 and DIMREGEN recomputes the diameter to 16. DIMASSOC 1 keeps it
  ;; non-associative so regen reads the stored defpoints, not the live circle.
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-set-sysvar mock "DIMASSOC" 1)
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimdiameter" "5,0" "10,0"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      (clautolisp.cador::%entity-set-group dim 15 (list 8.0d0 0.0d0 0.0d0))
      (clautolisp.cador::%entity-set-group dim 10 (list -8.0d0 0.0d0 0.0d0))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (is (< (abs (- 16.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9)))))

(test command-dimregen-recomputes-an-angular-dimension
  ;; DIMREGEN regenerates a 3-point angular dimension from its stored geometry (vertex 15,
  ;; ray endpoints 13 / 14, arc location 10). A 90 degree angle (rays +x and +y); move the
  ;; second ray endpoint (group 14) to 10,10 (45 degrees) and DIMREGEN recomputes the
  ;; measured angle (group 42) to 45.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimangular" "0,0" "10,0" "0,10" "5,5"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (is (< (abs (- 90.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-6))
      (clautolisp.cador::%entity-set-group dim 14 (list 10.0d0 10.0d0 0.0d0))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (is (< (abs (- 45.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-6)))))

(test command-dimregen-recomputes-an-arc-length-dimension
  ;; DIMREGEN regenerates an arc-length dimension from its stored geometry (centre 15,
  ;; measured-arc endpoints 13 / 14, dimension-arc point 10). A quarter arc r10 at the
  ;; origin measures length 10*pi/2 = 15.708; move the stored arc end (group 14) to
  ;; (-10,0), a half sweep, and DIMREGEN recomputes the length (group 42) to 10*pi =
  ;; 31.416. This also exercises the type-5 subclass split: an arc-length dimension
  ;; (AcDbArcDimension) must regen as arc-length, never as a 3-point angular dimension,
  ;; which shares the group-70 base type 5.
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-set-sysvar mock "DIMASSOC" 1)   ; non-associative: stored-defpoint path
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))
    (clautolisp.autolisp-host:host-command mock '("._dimarc" "10,0" "20,20"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      (is (< (abs (- (* 10.0d0 (/ pi 2.0d0))
                     (clautolisp.cador::%entity-group-value dim 42))) 1d-3))
      (clautolisp.cador::%entity-set-group dim 14 (list -10.0d0 0.0d0 0.0d0))
      (clautolisp.cador::%cmd-dimregen mock nil)
      (is (< (abs (- (* 10.0d0 pi)
                     (clautolisp.cador::%entity-group-value dim 42))) 1d-3)))))

(test command-dimregen-recomputes-an-arc-length-from-its-live-arc
  ;; True associativity for arc-length (deferred-cadgui-dimension-associativity): a DIMARC
  ;; created with DIMASSOC 2 tracks the arc it measures. Widen the LIVE arc from a quarter
  ;; sweep (length 10*pi/2) to a half sweep (length 10*pi) by moving its end angle, and
  ;; DIMREGEN recomputes the length from the live arc, not the dimension's stored endpoints.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._arc" "10,0" "7.0710678,7.0710678" "0,10"))       ; quarter arc r10, 0..90 deg
    (let ((arc (clautolisp.cador::cador-find-entity-by-handle
                mock (clautolisp.cador::ename->handle
                      (clautolisp.autolisp-host:host-entlast mock) 'entmod mock))))
      (clautolisp.autolisp-host:host-command mock '("._dimarc" "10,0" "20,20"))
      (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
        (is (< (abs (- (* 10.0d0 (/ pi 2.0d0))
                       (clautolisp.cador::%entity-group-value dim 42))) 1d-3))
        ;; widen the live arc's end angle 90 -> 180 degrees (group 51 is radians internally)
        (clautolisp.cador::%entity-set-group arc 51 pi)
        (clautolisp.cador::%cmd-dimregen mock nil)
        (is (< (abs (- (* 10.0d0 pi)
                       (clautolisp.cador::%entity-group-value dim 42))) 1d-3))))))

(test command-dimregen-and-scale-regenerate-a-jogged-dimension
  ;; deferred-cadgui-dimension-associativity-followups item 2: a jogged radius dimension
  ;; (group-70 type 4, AcDbRadialDimensionLarge) is now regenerable and associative. Probe
  ;; (AutoCAD 2022 + BricsCAD V26, probe-dimdefpoints) established group 14 = midpoint(13,15),
  ;; so cador stores it and regen re-derives it; the group-15 chord direction is preserved and
  ;; rescaled, so the vendor divergence on where 15 sits does not affect regen.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimjogged" "5,0" "5,5" "15,0" "10,2"))
    (let ((dim (first (clautolisp.cador::%all-dimensions mock))))
      ;; still a jogged dimension, measuring R = 5
      (is (clautolisp.cador::%dimension-has-subclass-p dim "AcDbRadialDimensionLarge"))
      (is (< (abs (- 5.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      ;; explicit DIMREGEN regenerates it (returns the entity, not NIL), still jogged, R = 5,
      ;; and group 14 is the midpoint of 13 and 15
      (is (clautolisp.cador::%regen-dimension mock dim))
      (is (clautolisp.cador::%dimension-has-subclass-p dim "AcDbRadialDimensionLarge"))
      (is (< (abs (- 5.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
      (let ((g13 (clautolisp.cador::%dimension-defpoint dim 13))
            (g14 (clautolisp.cador::%dimension-defpoint dim 14))
            (g15 (clautolisp.cador::%dimension-defpoint dim 15)))
        (is (< (abs (- (first g14) (* 0.5d0 (+ (first g13) (first g15))))) 1d-6))
        (is (< (abs (- (second g14) (* 0.5d0 (+ (second g13) (second g15))))) 1d-6)))
      ;; true associativity: scale ONLY the circle x2 about the origin -> the jogged
      ;; dimension auto-recomputes to R = 10 via the post-commit flush, no explicit DIMREGEN
      (let ((ss (host-ssget mock '((0 . "CIRCLE")) :mode "X")))
        (clautolisp.autolisp-host:host-command mock (list "._scale" ss "" "0,0" "2"))
        (is (< (abs (- 10.0d0 (clautolisp.cador::%entity-group-value dim 42))) 1d-9))
        (is (clautolisp.cador::%dimension-has-subclass-p dim "AcDbRadialDimensionLarge"))))))

(test command-dimcontinue-chains-ordinate-dimensions
  ;; item 2 (deferred-cadgui-dimensioning-depth): DIMCONTINUE after an ordinate
  ;; dimension adds ordinate dimensions on the SAME datum axis. Base: an X-datum
  ;; ordinate at feature (4,7) with a vertical leader to (4,12) (measures x = 4);
  ;; continue through (8,7) and (12,7) -> two more X-datum ordinate dimensions
  ;; measuring x = 8 and x = 12.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimordinate" "4,7" "4,12"))
    (clautolisp.autolisp-host:host-command mock '("._dimcontinue" "8,7" "12,7" ""))
    (let ((dims '()) (e (host-entnext mock nil)))
      (loop while e
            do (let ((d (host-entget mock e)))
                 (when (string= "DIMENSION" (autolisp-string-value (cdr (assoc 0 d))))
                   (push d dims)))
               (setq e (host-entnext mock e)))
      (setf dims (nreverse dims))
      (is (= 3 (length dims)))                           ; base + 2 continued segments
      (dolist (d dims)
        (is (= 102 (cdr (assoc 70 d)))))                 ; 6 ordinate | 64 X-datum | 32 block
      (is (equal '(4.0d0 8.0d0 12.0d0)                   ; measured x, creation order
                 (mapcar (lambda (d) (cdr (assoc 42 d))) dims))))))

(test command-dimcenter-draws-a-center-cross
  ;; DIMCENTER on a circle draws two model-space LINEs through the centre (a cross);
  ;; it is not an associative DIMENSION.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimcenter" "5,0"))
    (is (equal '("CIRCLE" "LINE" "LINE") (%ct-types mock)))))

(test command-dimangular-measures-the-angle-between-two-rays
  ;; DIMANGULAR vertex (0,0), rays to (1,0) and (0,1), arc through (1,1): a
  ;; DIMENSION of group-70 type 5 (3-point angular) | 32, measuring 90 degrees.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimangular" "0,0" "1,0" "0,1" "1,1"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (let ((blk (autolisp-string-value (%ct-group data 2))))
        (is (and (>= (length blk) 2) (string= "*D" (subseq blk 0 2)))))     ; anonymous *D block
      (is (= 37 (%ct-group data 70)))                                        ; 5 angular | 32 block ref
      (is (< (abs (- 90.0d0 (%ct-group data 42))) 1d-6)))))                  ; angle in degrees

(test command-dimordinate-measures-a-feature-coordinate
  ;; DIMORDINATE feature (3,4), leader straight up to (3,9) -> a near-vertical
  ;; leader, so an X-datum ordinate (group-70 type 6 | 64 X-type | 32 block ref =
  ;; 102), measuring the feature's X coordinate 3.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimordinate" "3,4" "3,9"))
    (let ((data (%ct-last-data mock)))
      (is (string= "DIMENSION" (autolisp-string-value (%ct-group data 0))))
      (is (= 102 (%ct-group data 70)))                                       ; 6 ordinate | 64 X | 32
      (is (< (abs (- 3.0d0 (%ct-group data 42))) 1d-9)))))                   ; X = 3

(test dim-apply-dimzin-suppresses-decimal-zeros
  ;; DIMZIN bit 8 drops trailing zeros (and a then-bare point); bit 4 drops a
  ;; single leading zero before the point; both compose; a value with no decimal
  ;; point is left alone; DIMZIN 0 changes nothing.
  (is (string= "12.5"  (clautolisp.cador::%dim-apply-dimzin "12.5000" 8)))
  (is (string= "30"    (clautolisp.cador::%dim-apply-dimzin "30.0000" 8)))
  (is (string= "12.5000" (clautolisp.cador::%dim-apply-dimzin "12.5000" 0)))
  (is (string= ".5"    (clautolisp.cador::%dim-apply-dimzin "0.5000" (logior 4 8))))
  (is (string= "-.25"  (clautolisp.cador::%dim-apply-dimzin "-0.2500" (logior 4 8))))
  (is (string= "100"   (clautolisp.cador::%dim-apply-dimzin "100" 8))))

(test dim-apply-dimpost-wraps-the-measurement
  ;; An empty DIMPOST leaves the text; "<>" substitutes the measurement; a plain
  ;; DIMPOST is a suffix.
  (is (string= "12.5"     (clautolisp.cador::%dim-apply-dimpost "12.5" "")))
  (is (string= "12.5mm"   (clautolisp.cador::%dim-apply-dimpost "12.5" "mm")))
  (is (string= "12.5 mm"  (clautolisp.cador::%dim-apply-dimpost "12.5" "<> mm")))
  (is (string= "[12.5]"   (clautolisp.cador::%dim-apply-dimpost "12.5" "[<>]"))))

(test dim-linear-value-text-honours-dimlunit-modes
  ;; %dim-linear-value-text formats the measurement per DIMLUNIT, reusing the same
  ;; runtime formatters RTOS uses: decimal (2) with DIMDEC/DIMZIN, and scientific
  ;; (1) / engineering (3) / architectural (4) / fractional (5). 17.5 inches is the
  ;; vendors' canonical example for the feet-and-inches and fractional modes, so a
  ;; dimension reads like (rtos 17.5 DIMLUNIT DIMDEC).
  (let ((mock (make-cador)))
    (flet ((txt (lunit dec meas)
             (setf (sysvar-cell-value (cador-sysvar mock "DIMLUNIT")) lunit)
             (setf (sysvar-cell-value (cador-sysvar mock "DIMDEC")) dec)
             (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 0)
             (clautolisp.cador::%dim-linear-value-text mock meas)))
      (is (string= "12.50"      (txt 2 2 12.5d0)))      ; decimal, 2 places
      (is (string= "1.00E+02"   (txt 1 2 100.0d0)))     ; scientific
      (is (string= "1'-5.50\""  (txt 3 2 17.5d0)))      ; engineering
      (is (string= "1'-5 1/2\"" (txt 4 2 17.5d0)))      ; architectural
      (is (string= "17 1/2"     (txt 5 2 17.5d0))))))    ; fractional

(test dim-angular-value-text-honours-dimaunit-modes
  ;; %dim-angular-value-text formats a swept angle (in radians) per DIMAUNIT,
  ;; reusing the same runtime ANGTOS formatters the ANGTOS builtin uses, so an
  ;; angular dimension reads like (angtos angle DIMAUNIT DIMADEC): decimal
  ;; degrees (0, with a %%d glyph), deg/min/sec (1), gradians (2, g), radians
  ;; (3, r). pi/4 is 45 degrees exactly (dividing pi by 4 is exact in float), so
  ;; = 50 grads and ~0.79 rad. At DIMADEC 2 the dms mode rounds to whole minutes.
  (let ((mock (make-cador))
        (quarter (/ pi 4)))
    (flet ((txt (aunit adec ang)
             (setf (sysvar-cell-value (cador-sysvar mock "DIMAUNIT")) aunit)
             (setf (sysvar-cell-value (cador-sysvar mock "DIMADEC")) adec)
             (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 0)
             (clautolisp.cador::%dim-angular-value-text mock ang)))
      (is (string= "45.00%%d" (txt 0 2 quarter)))   ; decimal degrees
      (is (string= "45d0'"    (txt 1 2 quarter)))   ; deg/min/sec, minute precision
      (is (string= "50.00g"   (txt 2 2 quarter)))   ; gradians
      (is (string= "0.79r"    (txt 3 2 quarter)))   ; radians
      ;; surveyor (4): a bearing, shared with the ANGTOS builtin's mode 4 via the
      ;; runtime %angtos-surveyor-core -- de-gated so cador reaches it. 45 deg is an
      ;; east-quadrant direction "N 45d E" (east quadrant chosen so the West letter,
      ;; which is locale-dependent, never enters this assertion).
      (setf (sysvar-cell-value (cador-sysvar mock "UNITMODE")) 0)
      (is (string= "N 45d0' E" (txt 4 2 quarter)))  ; surveyor, minute precision
      (is (string= "N 45d E"   (txt 4 0 quarter)))  ; surveyor, degree precision
      ;; DIMADEC -1 follows DIMDEC; at DIMDEC 0 the decimals drop.
      (setf (sysvar-cell-value (cador-sysvar mock "DIMDEC")) 0)
      (is (string= "45%%d" (txt 0 -1 quarter))))))

(test dim-angular-text-applies-dimapost
  ;; %dim-angular-text wraps the DIMAUNIT value with DIMAPOST (the angular
  ;; DIMPOST): "<> deg" substitutes the 45-degree decimal value at DIMADEC 0.
  (let ((mock (make-cador)))
    (setf (sysvar-cell-value (cador-sysvar mock "DIMAUNIT")) 0)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMADEC")) 0)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMAPOST")) "<> deg")
    (is (string= "45%%d deg"
                 (clautolisp.cador::%dim-angular-text mock (/ pi 4))))))

(test dim-radial-text-honours-dimlunit-and-dimzin
  ;; %dim-radial-text keeps the R / %%c (diameter) prefix but routes the number
  ;; through %dim-linear-value-text, so a radius reads in the drawing's linear
  ;; units and honours DIMZIN zero suppression -- like a linear dimension. At the
  ;; default DIMZIN 0 the text is unchanged (R5.0000); DIMZIN 8 drops the trailing
  ;; zeros (R5), and architectural DIMLUNIT reaches the radial text too.
  (let ((mock (make-cador)))
    (flet ((rad (prefix meas) (clautolisp.cador::%dim-radial-text mock meas prefix)))
      (setf (sysvar-cell-value (cador-sysvar mock "DIMLUNIT")) 2)
      (setf (sysvar-cell-value (cador-sysvar mock "DIMDEC")) 4)
      (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 0)
      (is (string= "R5.0000"  (rad "R" 5.0d0)))         ; default: unchanged
      (is (string= "%%c10.0000" (rad "%%c" 10.0d0)))
      (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 8)
      (is (string= "R5"       (rad "R" 5.0d0)))          ; DIMZIN 8 drops zeros
      (is (string= "%%c10"    (rad "%%c" 10.0d0)))
      ;; architectural DIMLUNIT reaches radial text (17.5 inches = 1'-5 1/2")
      (setf (sysvar-cell-value (cador-sysvar mock "DIMLUNIT")) 4)
      (setf (sysvar-cell-value (cador-sysvar mock "DIMDEC")) 2)
      (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 0)
      (is (string= "R1'-5 1/2\"" (rad "R" 17.5d0))))))

(test dim-radial-text-honours-dimpost-prefix-rule
  ;; DIMPOST interacts with the automatic R / %%c prefix as AutoCAD 2022 composes
  ;; it (probe-dimpost-radial): a plain-suffix DIMPOST KEEPS the prefix and is
  ;; appended ("R12.5mm"); a DIMPOST that contains "<>" SUPPRESSES the prefix and
  ;; the measurement replaces "<>" ("[12.5]", not "R[12.5]"). Empty DIMPOST is
  ;; just the prefixed number.
  (let ((mock (make-cador)))
    (flet ((rad (prefix meas) (clautolisp.cador::%dim-radial-text mock meas prefix)))
      (setf (sysvar-cell-value (cador-sysvar mock "DIMLUNIT")) 2)
      (setf (sysvar-cell-value (cador-sysvar mock "DIMDEC")) 1)
      (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 0)
      ;; empty DIMPOST: prefix + number
      (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "")
      (is (string= "R12.5"   (rad "R" 12.5d0)))
      (is (string= "%%c25.0" (rad "%%c" 25.0d0)))
      ;; plain suffix: prefix KEPT, DIMPOST appended
      (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "mm")
      (is (string= "R12.5mm"   (rad "R" 12.5d0)))
      (is (string= "%%c25.0mm" (rad "%%c" 25.0d0)))
      ;; bare substitution: prefix SUPPRESSED
      (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "<>")
      (is (string= "12.5" (rad "R" 12.5d0)))
      ;; bracketed substitution: prefix SUPPRESSED, brackets around number only
      (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "[<>]")
      (is (string= "[12.5]" (rad "R" 12.5d0)))
      (is (string= "[25.0]" (rad "%%c" 25.0d0)))
      ;; prefix+suffix substitution: prefix SUPPRESSED
      (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "pre<>post")
      (is (string= "pre12.5post" (rad "R" 12.5d0))))))

(test command-dimstyle-save-and-restore-round-trips-dim-vars
  ;; DIMSTYLE Save writes the current DIM* sysvars into a named :dimstyle record,
  ;; each under its DXF group code; changing a var then Restore brings it back and
  ;; sets DIMSTYLE to the style name. Storing under the real codes (DIMTXT 140,
  ;; DIMCLRD 176, DIMPOST 3) keeps the record faithful to the DXF form.
  (let ((mock (make-cador)))
    (setf (sysvar-cell-value (cador-sysvar mock "DIMTXT")) 0.25d0)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMCLRD")) 3)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "mm")
    (clautolisp.autolisp-host:host-command mock '("._dimstyle" "save" "MY"))
    (is (string= "MY" (clautolisp.cador::%sysvar-value mock "DIMSTYLE" nil)))
    (let* ((rec (clautolisp.cador::cador-find-table-record mock :dimstyle "MY"))
           (data (clautolisp.cador::symbol-table-record-data rec)))
      (is (eql 0.25d0 (cdr (assoc 140 data))))      ; DIMTXT
      (is (eql 3 (cdr (assoc 176 data))))           ; DIMCLRD
      (is (string= "mm" (cdr (assoc 3 data)))))     ; DIMPOST
    ;; change the vars, then Restore brings the saved values back
    (setf (sysvar-cell-value (cador-sysvar mock "DIMTXT")) 9.9d0)
    (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "XX")
    (clautolisp.autolisp-host:host-command mock '("._dimstyle" "restore" "MY"))
    (is (eql 0.25d0 (sysvar-cell-value (cador-sysvar mock "DIMTXT"))))
    (is (string= "mm" (sysvar-cell-value (cador-sysvar mock "DIMPOST"))))
    (is (string= "MY" (clautolisp.cador::%sysvar-value mock "DIMSTYLE" nil)))))

(test command-dimstyle-restore-missing-style-is-a-noop
  ;; Restoring a style that was never saved leaves DIMSTYLE unchanged.
  (let* ((mock (make-cador))
         (before (clautolisp.cador::%sysvar-value mock "DIMSTYLE" nil)))
    (clautolisp.autolisp-host:host-command mock '("._dimstyle" "restore" "NOPE"))
    (is (equal before (clautolisp.cador::%sysvar-value mock "DIMSTYLE" nil)))
    (is (null (clautolisp.cador::cador-find-table-record mock :dimstyle "NOPE")))))

(test command-dimstyle-listings-emit-to-prompt-output
  ;; deferred-dimstyle-command: DIMSTYLE ? / STatus / Variables write human-readable
  ;; listings to the prompt output (host-prompt -> cador-prompt-output). ? lists the
  ;; saved style names; STatus names the current style and lists its scalar DIM*
  ;; values; Variables [NAME] lists a named (or the current) style's stored values;
  ;; an unknown style reports so. (The listing text is clautolisp's own TUI form, a
  ;; documented deviation; value fidelity is covered by the Save/Restore tests.)
  (let ((mock (make-cador)))
    (flet ((drain () (get-output-stream-string (clautolisp.cador::cador-prompt-output mock))))
      (setf (sysvar-cell-value (cador-sysvar mock "DIMTXT")) 0.25d0)
      (clautolisp.autolisp-host:host-command mock '("._dimstyle" "save" "MY"))
      (drain)                                          ; discard the Save command echo
      (clautolisp.autolisp-host:host-command mock '("._dimstyle" "?"))
      (let ((out (drain)))
        (is (search "Dimension styles" out))
        (is (search "MY" out)))
      (clautolisp.autolisp-host:host-command mock '("._dimstyle" "_st"))
      (let ((out (drain)))
        (is (search "Current dimension style: MY" out))
        (is (search "DIMTXT" out)))
      (clautolisp.autolisp-host:host-command mock '("._dimstyle" "_v" "MY"))
      (let ((out (drain)))
        (is (search "Dimension style MY" out))
        (is (search "DIMTXT" out)))
      (clautolisp.autolisp-host:host-command mock '("._dimstyle" "_v" "NOPE"))
      (is (search "No dimension style NOPE" (drain))))))

(test command-dimstyle-save-and-restore-handle-reference-vars
  ;; The handle-reference DIM* vars (DIMTXSTY 340 text style, DIMLTYPE 345
  ;; linetype, ...) name OTHER symbol-table records. Save resolves the name to
  ;; that record's HANDLE and stores it under the DXF pointer code (so entget
  ;; shows an ename, the vendor contract); Restore resolves the handle back to a
  ;; name. Round-trips through a style switch: Standard/Continuous -> saved ->
  ;; Title/BYLAYER -> restored -> Standard/Continuous.
  (let ((mock (make-cador)))
    ;; a second text style to switch away to (Continuous + BYLAYER linetypes are
    ;; seeded already)
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.cador::make-symbol-table-record
           :kind :style :name "Title"
           :data (list (cons 0 "STYLE") (cons 2 "Title"))))
    (setf (sysvar-cell-value (cador-sysvar mock "DIMTXSTY")) "Standard")
    (setf (sysvar-cell-value (cador-sysvar mock "DIMLTYPE")) "Continuous")
    (clautolisp.autolisp-host:host-command mock '("._dimstyle" "save" "HR"))
    ;; the saved record carries the referenced records' HANDLES, not the names
    (let* ((rec (clautolisp.cador::cador-find-table-record mock :dimstyle "HR"))
           (data (clautolisp.cador::symbol-table-record-data rec))
           (style (clautolisp.cador::cador-find-table-record mock :style "Standard"))
           (ltype (clautolisp.cador::cador-find-table-record mock :ltype "Continuous")))
      (is (string= (clautolisp.cador::symbol-table-record-id style)
                   (cdr (assoc 340 data))))   ; DIMTXSTY -> Standard's handle
      (is (string= (clautolisp.cador::symbol-table-record-id ltype)
                   (cdr (assoc 345 data)))))  ; DIMLTYPE -> Continuous's handle
    ;; switch the vars away, then Restore brings the names back
    (setf (sysvar-cell-value (cador-sysvar mock "DIMTXSTY")) "Title")
    (setf (sysvar-cell-value (cador-sysvar mock "DIMLTYPE")) "BYLAYER")
    (clautolisp.autolisp-host:host-command mock '("._dimstyle" "restore" "HR"))
    (is (string= "Standard" (sysvar-cell-value (cador-sysvar mock "DIMTXSTY"))))
    (is (string= "Continuous" (sysvar-cell-value (cador-sysvar mock "DIMLTYPE"))))))

(test command-dimlinear-text-honours-dimpost-and-dimzin
  ;; A DIMLINEAR measuring 10 with DIMZIN 8 (drop trailing zeros) and DIMPOST
  ;; "<> mm": the MTEXT member of the dimension's *D block reads "10 mm", not the
  ;; raw "10.0000".
  (let ((mock (make-cador)))
    (setf (sysvar-cell-value (cador-sysvar mock "DIMPOST")) "<> mm")
    (setf (sysvar-cell-value (cador-sysvar mock "DIMZIN")) 8)
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let* ((data (%ct-last-data mock))
           (blkname (autolisp-string-value (%ct-group data 2)))
           (rec (host-tblobjname mock "BLOCK" blkname))
           (text nil))
      (loop for e = (host-entnext mock rec) then (host-entnext mock e)
            while e
            do (let ((ed (host-entget mock e)))
                 (when (string= "MTEXT" (autolisp-string-value (%ct-group ed 0)))
                   (setf text (autolisp-string-value (%ct-group ed 1))))))
      (is (string= "10 mm" text)))))

(test command-leader-draws-a-leader-with-an-annotation
  ;; LEADER through (0,0)-(5,2), then "Note": an MTEXT annotation at the last
  ;; vertex plus a LEADER entity carrying the two vertices (group 76 = 2) and the
  ;; MTEXT-annotation flag (group 73 = 3).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._leader" "0,0" "5,2" "" "Note"))
    (is (equal '("MTEXT" "LEADER") (%ct-types mock)))                        ; annotation + leader
    (let ((data (%ct-last-data mock)))
      (is (string= "LEADER" (autolisp-string-value (%ct-group data 0))))
      (is (= 2 (%ct-group data 76)))                                         ; vertex count
      (is (= 3 (%ct-group data 73))))))                                      ; MTEXT annotation

(test command-qleader-accepts-several-vertices
  ;; QLEADER through (0,0)-(4,0)-(6,2), then "R5": a LEADER of three vertices
  ;; (group 76 = 3) with the MTEXT annotation.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._qleader" "0,0" "4,0" "6,2" "" "R5"))
    (is (equal '("MTEXT" "LEADER") (%ct-types mock)))
    (let ((data (%ct-last-data mock)))
      (is (string= "LEADER" (autolisp-string-value (%ct-group data 0))))
      (is (= 3 (%ct-group data 76))))))

(test command-mleader-creates-a-multileader-with-context-data
  ;; MLEADER arrowhead (0,0), landing (8,5), text "Note": a MULTILEADER / AcDbMLeader
  ;; carrying the nested CONTEXT_DATA{ ... LEADER{ ... } } block and the text string.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._mleader" "0,0" "8,5" "Note"))
    (is (equal '("MULTILEADER") (%ct-types mock)))
    (let ((data (%ct-last-data mock)))
      (is (string= "MULTILEADER" (autolisp-string-value (%ct-group data 0))))
      (is (string= "CONTEXT_DATA{" (autolisp-string-value (%ct-group data 300)))) ; nested context
      (is (string= "LEADER{" (autolisp-string-value (%ct-group data 302))))       ; leader sub-block
      (is (string= "Note" (autolisp-string-value (%ct-group data 304)))))))       ; the label text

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

(test command-layer-ltype-sets-the-linetype
  ;; LAYER Ltype now stores the linetype name on the layer record (group 6),
  ;; instead of only ensuring the layer exists. A comma-list is honoured.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._layer" "_ltype" "DASHED" "WALLS,DOORS" ""))
    (is (string= "DASHED" (clautolisp.cador::%layer-record-group mock "WALLS" 6)))
    (is (string= "DASHED" (clautolisp.cador::%layer-record-group mock "DOORS" 6)))
    ;; A layer that got no Ltype keeps the default Continuous.
    (clautolisp.autolisp-host:host-command mock '("._layer" "_n" "PLAIN" ""))
    (is (string= "Continuous" (clautolisp.cador::%layer-record-group mock "PLAIN" 6)))))

(test command-layer-lweight-sets-the-lineweight
  ;; LAYER LWeight stores the lineweight on the layer record (group 370) in 1/100 mm,
  ;; as CHPROP's LWeight does on an entity; a comma-list is honoured, and Default is -3.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._layer" "_lw" "0.30" "WALLS,DOORS" ""))
    (is (= 30 (clautolisp.cador::%layer-record-group mock "WALLS" 370)))
    (is (= 30 (clautolisp.cador::%layer-record-group mock "DOORS" 370)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_lw" "default" "SLAB" ""))
    (is (= -3 (clautolisp.cador::%layer-record-group mock "SLAB" 370)))))

(test command-layer-plot-sets-the-plot-flag
  ;; LAYER Plot stores the plot preference on the layer record (group 290): Noplot -> 0,
  ;; Plot -> 1.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_p" "_n" "HIDDEN" ""))
    (is (eql 0 (clautolisp.cador::%layer-record-group mock "HIDDEN" 290)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_p" "_p" "SHOWN" ""))
    (is (eql 1 (clautolisp.cador::%layer-record-group mock "SHOWN" 290)))))

(test command-layer-state-save-and-restore-round-trips-settings
  ;; -LAYER stAte Save snapshots the layer settings under a name; Restore writes them
  ;; back. Save WALLS at colour 1 (on); change it to colour 3 and off; Restore returns it
  ;; to colour 1 (positive = on).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_m" "WALLS" "_c" "1" "WALLS" ""))
    (is (eql 1 (clautolisp.cador::%layer-record-group mock "WALLS" 62)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_state" "_save" "BASE" ""))
    ;; mutate: off (colour sign goes negative) then recolour 3 (stays off -> -3)
    (clautolisp.autolisp-host:host-command mock '("._layer" "_off" "WALLS" "_c" "3" "WALLS" ""))
    (is (eql 3 (abs (clautolisp.cador::%layer-record-group mock "WALLS" 62))))
    ;; restore: back to colour 1, positive (on)
    (clautolisp.autolisp-host:host-command mock '("._layer" "_state" "_restore" "BASE" ""))
    (is (eql 1 (clautolisp.cador::%layer-record-group mock "WALLS" 62)))))

(test command-layer-state-delete-drops-the-snapshot
  ;; -LAYER stAte Delete removes a saved state so a later Restore is a no-op.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_m" "WALLS" "_c" "2" "WALLS" ""))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_state" "_save" "S" ""))
    (is (not (null (gethash "S" (clautolisp.cador::cador-layer-states mock)))))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_state" "_delete" "S" ""))
    (is (null (gethash "S" (clautolisp.cador::cador-layer-states mock))))
    ;; recolour, then a restore of the deleted state changes nothing
    (clautolisp.autolisp-host:host-command mock '("._layer" "_c" "5" "WALLS" ""))
    (clautolisp.autolisp-host:host-command mock '("._layer" "_state" "_restore" "S" ""))
    (is (eql 5 (clautolisp.cador::%layer-record-group mock "WALLS" 62)))))

(test command-reinit-reloads-the-specified-aliases
  ;; REINIT resets the session command-alias table to the specified (embedded)
  ;; one, discarding a table a prior load installed -- the vendors' PGP reload.
  (let ((mock (make-cador)))
    (setf (clautolisp.autolisp-host:host-command-aliases mock)
          '(("ZZ" . "CIRCLE")))
    (is (equal '(("ZZ" . "CIRCLE"))
               (clautolisp.cador::cador-session-command-aliases mock)))
    (clautolisp.autolisp-host:host-command mock '("._reinit"))
    (is (eq :specified (clautolisp.cador::cador-session-command-aliases mock)))))

(test command-dxfout-destination-forces-a-dxf-name
  ;; The output name defaults to <drawing>.dxf, and a given name with no type
  ;; gets .dxf -- so the default path never lands on a .dwg; an explicit name
  ;; with a type is honoured.
  (let ((d (clautolisp.cador::cador-active-drawing (make-cador))))
    (is (string= "dxf" (pathname-type
                        (pathname (clautolisp.cador::%dxf-destination "plan" d)))))
    (is (string= "dxf" (pathname-type
                        (pathname (clautolisp.cador::%dxf-destination nil d)))))
    (is (string= "dxf" (pathname-type
                        (pathname (clautolisp.cador::%dxf-destination "plan.dxf" d)))))))

(test command-dxfout-writes-dxf-whatever-the-default-format
  ;; DXFOUT writes DXF even when the default drawing format is DWG (the gap
  ;; that aliasing DXFOUT to SAVEAS left: SAVEAS with no format answer uses the
  ;; default format).
  (uiop:with-temporary-file (:pathname path :type "dxf")
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
      (clautolisp.cador::cador-set-sysvar mock "CLAUTOLISPDEFAULTDRAWINGFORMAT" "DWG")
      (clautolisp.autolisp-host:host-command mock (list "._dxfout" (namestring path)))
      (is (probe-file path))
      (let ((text (with-open-file (in path :external-format :latin-1)
                    (let ((buf (make-string (file-length in))))
                      (read-sequence buf in)
                      buf))))
        ;; ASCII DXF: the section markers are present (ENTITIES can sit past a
        ;; large HEADER section, so the whole file is read) and it does not
        ;; begin with the DWG "AC10xx" magic.
        (is (search "SECTION" text))
        (is (search "ENTITIES" text))
        (is (not (eql 0 (search "AC10" text))))))))

(test command-dxfin-merges-a-dxf-file-into-the-current-drawing
  ;; DXFIN reads a DXF file and MERGES it into the current drawing (unlike
  ;; OPEN, which opens it as a separate document): a new layer is brought in
  ;; and the file's model-space entities appear in the current drawing.
  (uiop:with-temporary-file (:pathname path :type "dxf")
    ;; A source drawing with a new layer "IMPORTED" and two entities on it,
    ;; written out as DXF. The layer record carries the markers a real one has
    ;; (0/LAYER and the AcDb subclasses) so it round-trips through the codec.
    (let* ((src (make-cador))
           (sdwg (clautolisp.cador::cador-active-drawing src)))
      (clautolisp.drawing:add-table-record
       sdwg (clautolisp.drawing:make-symbol-table-record
             :kind :layer :name "IMPORTED"
             :data '((0 . "LAYER") (100 . "AcDbSymbolTableRecord")
                     (100 . "AcDbLayerTableRecord") (2 . "IMPORTED")
                     (70 . 0) (62 . 3) (6 . "Continuous"))))
      (clautolisp.drawing:add-entity
       sdwg '((0 . "CIRCLE") (8 . "IMPORTED") (10 1.0 1.0 0.0) (40 . 2.0)))
      (clautolisp.drawing:add-entity
       sdwg '((0 . "LINE") (8 . "IMPORTED") (10 0.0 0.0 0.0) (11 5.0 5.0 0.0)))
      (clautolisp.autolisp-host:host-command src (list "._dxfout" (namestring path))))
    ;; A fresh drawing; DXFIN the file; the layer and entities merge in.
    (let* ((mock (make-cador))
           (dwg (clautolisp.cador::cador-active-drawing mock)))
      (clautolisp.autolisp-host:host-command mock (list "._dxfin" (namestring path)))
      (is (not (null (cador-find-table-record mock :layer "IMPORTED"))))
      (let ((on-imported 0))
        (clautolisp.drawing:map-entities
         (lambda (e)
           (when (equal "IMPORTED" (cdr (assoc 8 (clautolisp.drawing:entity-dxf e))))
             (incf on-imported)))
         dwg)
        (is (= 2 on-imported))))))

(test command-wblock-writes-a-block-to-a-standalone-dxf
  ;; WBLOCK <file> <block>: the block's geometry is written as a new DXF
  ;; drawing (block exploded into model space), and the current drawing's
  ;; identity is untouched (WBLOCK writes a copy, not the live drawing).
  (uiop:with-temporary-file (:pathname path :type "dxf")
    (let* ((mock (make-cador))
           (dwg (clautolisp.cador::cador-active-drawing mock)))
      (clautolisp.drawing:add-table-record
       dwg (clautolisp.drawing:make-symbol-table-record
            :kind :block-record :name "WIDGET"
            :data '((0 . "BLOCK_RECORD") (2 . "WIDGET") (70 . 0))))
      (clautolisp.drawing:add-block
       dwg "WIDGET" '((0 . "BLOCK") (2 . "WIDGET") (70 . 0) (10 0.0 0.0 0.0)))
      (clautolisp.drawing:add-table-record
       dwg (clautolisp.drawing:make-symbol-table-record
            :kind :layer :name "GEOM"
            :data '((0 . "LAYER") (100 . "AcDbSymbolTableRecord")
                    (100 . "AcDbLayerTableRecord") (2 . "GEOM") (70 . 0) (62 . 2))))
      (clautolisp.drawing:add-entity
       dwg '((0 . "LINE") (8 . "GEOM") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)) :block "WIDGET")
      (clautolisp.drawing:add-entity
       dwg '((0 . "CIRCLE") (8 . "GEOM") (10 2.0 2.0 0.0) (40 . 1.0)) :block "WIDGET")
      (let ((path-before (clautolisp.drawing:drawing-path dwg)))
        (clautolisp.autolisp-host:host-command mock (list "._wblock" (namestring path) "WIDGET"))
        (is (equal path-before (clautolisp.drawing:drawing-path dwg))))
      (is (probe-file path))
      (let ((out (clautolisp.drawing:read-drawing path)) (geom 0))
        (clautolisp.drawing:map-entities
         (lambda (e)
           (when (equal "GEOM" (cdr (assoc 8 (clautolisp.drawing:entity-dxf e))))
             (incf geom)))
         out)
        (is (= 2 geom))
        (is (not (null (clautolisp.drawing:find-table-record out :layer "GEOM"))))))))

(test command-qselect-filters-and-sets-the-pickfirst-selection
  ;; QSELECT builds a selection set by type / property and makes it the implied
  ;; (pickfirst) set -- (ssgetfirst) then returns it. (The vendors' QSELECT is a
  ;; dialog; clautolisp's headless prompt form is QSELECT <type> [<prop> <val>].)
  (let* ((mock (make-cador))
         (dwg (clautolisp.cador::cador-active-drawing mock)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "LINE") (8 . "WALLS") (62 . 1) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "LINE") (8 . "DOORS") (62 . 2) (10 0.0 0.0 0.0) (11 2.0 0.0 0.0)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "CIRCLE") (8 . "WALLS") (62 . 1) (10 5.0 5.0 0.0) (40 . 1.0)))
    (flet ((picked (host)
             (let ((first (clautolisp.cador::host-ssgetfirst host)))
               (if first (clautolisp.cador::host-sslength host (second first)) 0))))
      ;; by type: the two LINEs.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "LINE"))
      (is (= 2 (picked mock)))
      ;; any type on layer WALLS: the WALLS line + the WALLS circle.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "*" "Layer" "WALLS"))
      (is (= 2 (picked mock)))
      ;; type + colour: only the red (62 = 1) LINE.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "LINE" "Color" "1"))
      (is (= 1 (picked mock)))
      ;; no match clears the implied set.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "CIRCLE" "Layer" "DOORS"))
      (is (= 0 (picked mock))))))

(test command-qselect-exclude-and-append-apply-modes
  ;; QSELECT's How-to-apply axes: Exclude selects the complement, Append unions
  ;; the match with the current pickfirst set (deferred-cadgui-selection-submodes).
  (let* ((mock (make-cador))
         (dwg (clautolisp.cador::cador-active-drawing mock)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "LINE") (8 . "WALLS") (62 . 1) (10 0.0 0.0 0.0) (11 1.0 0.0 0.0)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "LINE") (8 . "DOORS") (62 . 2) (10 0.0 0.0 0.0) (11 2.0 0.0 0.0)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "CIRCLE") (8 . "WALLS") (62 . 1) (10 5.0 5.0 0.0) (40 . 1.0)))
    (flet ((picked (host)
             (let ((first (clautolisp.cador::host-ssgetfirst host)))
               (if first (clautolisp.cador::host-sslength host (second first)) 0))))
      ;; Exclude the LINEs -> only the CIRCLE remains.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "LINE" "Exclude"))
      (is (= 1 (picked mock)))
      ;; Start fresh with the two LINEs, then APPEND the WALLS circle -> 3.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "LINE"))
      (is (= 2 (picked mock)))
      (clautolisp.autolisp-host:host-command mock '("._qselect" "CIRCLE" "Append"))
      (is (= 3 (picked mock)))
      ;; Append with NO new match keeps the current set (does not clear it).
      (clautolisp.autolisp-host:host-command mock '("._qselect" "CIRCLE" "Layer" "DOORS" "Append"))
      (is (= 3 (picked mock)))
      ;; Append de-duplicates: appending the CIRCLE again stays at 3.
      (clautolisp.autolisp-host:host-command mock '("._qselect" "CIRCLE" "Append"))
      (is (= 3 (picked mock))))))

(test command-qselect-name-property-selects-by-block-name
  ;; The Name property (DXF group 2) selects, e.g., every INSERT of a block.
  (let* ((mock (make-cador))
         (dwg (clautolisp.cador::cador-active-drawing mock)))
    (clautolisp.drawing:add-block dwg "DESK" '((0 . "BLOCK") (2 . "DESK")))
    (clautolisp.drawing:add-block dwg "CHAIR" '((0 . "BLOCK") (2 . "CHAIR")))
    (clautolisp.drawing:add-entity
     dwg '((0 . "INSERT") (2 . "DESK") (8 . "0") (10 0.0 0.0 0.0)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "INSERT") (2 . "DESK") (8 . "0") (10 5.0 0.0 0.0)))
    (clautolisp.drawing:add-entity
     dwg '((0 . "INSERT") (2 . "CHAIR") (8 . "0") (10 9.0 0.0 0.0)))
    (flet ((picked (host)
             (let ((first (clautolisp.cador::host-ssgetfirst host)))
               (if first (clautolisp.cador::host-sslength host (second first)) 0))))
      (clautolisp.autolisp-host:host-command mock '("._qselect" "INSERT" "Name" "DESK"))
      (is (= 2 (picked mock))))))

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
             (is (gethash "ISO-25" (gethash :dimstyle (clautolisp.cador::cador-tables metric)))))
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


;;; --- CLAL-GRIPEDIT: grip-stretch through the action layer -------------
;;; The entity comes from a pick point (here a point string, which %pick-entity
;;; resolves to the entity under it); its value is also the grip pick, so the
;;; grip NEAREST the pick is the one stretched. See command-grip.lisp.

(test command-gripedit-stretches-a-line-endpoint-grip
  ;; Pick the endpoint grip at (10,0) of a line and drag it to (15,5): the
  ;; endpoint (group 11) moves, the other end (group 10) stays put.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-gripedit" "10,0" "15,5"))
    (let ((data (%ct-last-data mock)))
      (is (string= "LINE" (autolisp-string-value (%ct-group data 0))))
      (let ((a (%ct-group data 10)) (b (%ct-group data 11)))
        (is (< (abs (- 0.0d0 (first a))) 1d-6))        ; (0,0) unchanged
        (is (< (abs (- 0.0d0 (second a))) 1d-6))
        (is (< (abs (- 15.0d0 (first b))) 1d-6))        ; endpoint dragged to (15,5)
        (is (< (abs (- 5.0d0 (second b))) 1d-6))))))

(test command-gripedit-midpoint-grip-translates-the-whole-line
  ;; The midpoint grip is a :MOVE grip: dragging it from (5,0) to (5,3) shifts
  ;; the whole line up by 3 -- both ends move, keeping its length.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-gripedit" "5,0" "5,3"))
    (let ((data (%ct-last-data mock)))
      (let ((a (%ct-group data 10)) (b (%ct-group data 11)))
        (is (< (abs (- 0.0d0 (first a))) 1d-6))
        (is (< (abs (- 3.0d0 (second a))) 1d-6))        ; (0,0) -> (0,3)
        (is (< (abs (- 10.0d0 (first b))) 1d-6))
        (is (< (abs (- 3.0d0 (second b))) 1d-6))))))    ; (10,0) -> (10,3)

(test command-gripedit-quadrant-grip-resizes-a-circle
  ;; A circle's quadrant grips are :RADIUS grips: dragging the (5,0) quadrant of
  ;; a radius-5 circle to (8,0) resets the radius to 8; the centre stays.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._clal-gripedit" "5,0" "8,0"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (is (< (abs (- 8.0d0 (%ct-group data 40))) 1d-6))  ; radius 5 -> 8
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 0.0d0 (first c))) 1d-6))          ; centre unchanged
        (is (< (abs (- 0.0d0 (second c))) 1d-6))))))

(test command-gripedit-reports-the-grip-model-for-an-entity
  ;; The grip-point model backing the command: a line exposes two :VERTEX grips
  ;; (its ends) and one :MOVE grip (its midpoint).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let* ((e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value
                     (host-entlast mock))))
           (grips (clautolisp.cador:entity-grip-points e)))
      (is (= 3 (length grips)))
      (is (equal '(:vertex :vertex :move) (mapcar #'first grips)))
      (is (member '(:move 5.0d0 0.0d0) grips :test #'equal)))))

(test grip-at-point-gates-on-the-tolerance
  ;; grip-at-point returns a grip only when one is within the TOLERANCE box; unlike
  ;; %grip-nearest it does not return a far grip. The seam a mouse press uses to
  ;; decide whether it grabbed a grip (cadgui-interactive-ux-pass1 B3d).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((e (clautolisp.cador::cador-find-entity-by-handle
              mock (clautolisp.autolisp-runtime:autolisp-ename-value
                    (host-entlast mock)))))
      (let ((g (clautolisp.cador:grip-at-point e 10.2d0 0.1d0 0.5d0)))   ; near (10,0)
        (is (equal :vertex (first g)))
        (is (< (abs (- 10.0d0 (second g))) 1d-9)))
      (is (equal :move (first (clautolisp.cador:grip-at-point e 5.0d0 0.0d0 0.5d0)))) ; midpoint
      (is (null (clautolisp.cador:grip-at-point e 5.0d0 5.0d0 0.5d0))))))  ; far from all

(test cador-pick-first-entity-selects-and-clears
  ;; cador-pick-first-entity makes the entity under the point the current pick and
  ;; returns it; a point hitting nothing returns nil and clears the pick. The seam
  ;; an idle pick-first click uses (cadgui-interactive-ux-pass1 B3c).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((hit (clautolisp.cador:cador-pick-first-entity mock '(5.0d0 0.0d0))))  ; on the line
      (is (not (null hit)))
      (is (eq hit (clautolisp.cador:cador-last-pick mock))))
    (let ((miss (clautolisp.cador:cador-pick-first-entity mock '(5.0d0 5.0d0))))  ; off it
      (is (null miss))
      (is (null (clautolisp.cador:cador-last-pick mock))))))

;;; cadgui-3 slice 3c: noun-first selection (CLAL-PICK) + the CLAL-GRIPEDIT
;;; last-pick fallback that makes a centre MOVE grip editable (the cadgui
;;; hot-grip gesture feeds the grabbed grip's own coordinates).

(test command-pick-selects-the-entity-at-a-point
  ;; CLAL-PICK makes the entity at a point the current pick (cador-last-pick),
  ;; the cadgui noun-first selection; a point hitting nothing clears it.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "5,0"))
    (is (not (null (clautolisp.cador:cador-last-pick mock))))    ; the line is picked
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "99,99"))
    (is (null (clautolisp.cador:cador-last-pick mock)))))        ; empty space clears it

(test command-pick-tolerance-widens-the-gui-pickbox
  ;; A human GUI click lands a few hundredths of a unit off an object's outline.
  ;; With the exact headless tolerance (CADOR-PICK-TOLERANCE nil -> *PICK-TOLERANCE*
  ;; 1e-3) such a pick misses; once the shell sets a pickbox-scaled tolerance
  ;; (PICKBOX pixels / pixels-per-unit) the same point hits, while a driven /
  ;; headless pick keeps the exact behaviour
  ;; (cadgui-entsel-pickbox-and-selection-polish).
  (let ((mock (make-cador))
        (key  nil))
    (setf key (clautolisp.cador::cador-active-document-key mock))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    ;; 0.05 units off the outline -> a miss at the exact 1e-3 tolerance
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "5,0.05"))
    (is (null (clautolisp.cador:cador-last-pick mock)))
    ;; a shell sets a wider tolerance for its view scale -> the same point hits
    (clautolisp.cador:set-cador-pick-tolerance mock key 0.1d0)
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "5,0.05"))
    (is (not (null (clautolisp.cador:cador-last-pick mock))))
    ;; and a point genuinely far away still misses under the wider tolerance
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "5,9"))
    (is (null (clautolisp.cador:cador-last-pick mock)))
    ;; back to the exact headless tolerance -> the off-outline point misses again
    (clautolisp.cador:set-cador-pick-tolerance mock key nil)
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "5,0.05"))
    (is (null (clautolisp.cador:cador-last-pick mock)))))

(test command-missed-entsel-clears-the-pick-first-selection
  ;; MINOR 1: a missed interactive pick used to leave the previous pick's grips
  ;; drawn (cador-last-pick kept). An empty-space click now clears it, as the
  ;; vendors do on a click with nothing to select.
  (let ((mock (cador-with-input '("5,0" "99,99"))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    ;; first entsel picks the line on its outline
    (is (not (null (clautolisp.autolisp-host:host-entsel mock nil))))
    (is (not (null (clautolisp.cador:cador-last-pick mock))))
    ;; second entsel clicks empty space -> nil, and clears the stale selection
    (is (null (clautolisp.autolisp-host:host-entsel mock nil)))
    (is (null (clautolisp.cador:cador-last-pick mock)))))

;;; CIRCLE Ttr / Ttt tangency (deferred-cadgui-circle-tangent-geometry): the pure
;;; solver, then the engine commands that select + solve + draw.

(test circle-ttr-two-lines-picks-the-quadrant
  ;; A circle of radius 2 tangent to the x-axis and the y-axis sits at one of
  ;; (+/-2, +/-2); the pick points (one on each line) choose the quadrant.
  (let ((t1 (list :line 0d0 0d0 10d0 0d0 5d0 0d0))     ; x-axis, picked at (5,0)
        (t2 (list :line 0d0 0d0 0d0 10d0 0d0 5d0)))    ; y-axis, picked at (0,5)
    (let ((c (clautolisp.cador::circle-ttr t1 t2 2d0)))
      (is (not (null c)))
      (is (< (abs (- 2d0 (first c))) 1d-6))            ; first quadrant
      (is (< (abs (- 2d0 (second c))) 1d-6)))
    ;; pick the fourth quadrant on the y-axis -> (2,-2)
    (let ((c (clautolisp.cador::circle-ttr
              t1 (list :line 0d0 0d0 0d0 10d0 0d0 -5d0) 2d0)))
      (is (< (abs (- 2d0 (first c))) 1d-6))
      (is (< (abs (- -2d0 (second c))) 1d-6)))))

(test circle-ttr-line-and-circle-is-tangent-to-both
  ;; The solved centre lies at the radius from the line and at R+/-radius from
  ;; the circle's centre -- i.e. the circle is genuinely tangent to both.
  (let* ((t1 (list :line -10d0 0d0 10d0 0d0 0d0 1d0))  ; x-axis, pick above it
         (t2 (list :circle 0d0 4d0 1d0 0d0 3d0))        ; circle, pick toward the axis
         (c (clautolisp.cador::circle-ttr t1 t2 2d0)))
    (is (not (null c)))
    (is (< (abs (- 2d0 (abs (second c)))) 1d-6))        ; |y| = radius -> tangent to the axis
    (let ((d (sqrt (+ (* (first c) (first c))
                      (* (- (second c) 4d0) (- (second c) 4d0))))))
      (is (or (< (abs (- d 3d0)) 1d-6)                  ; external (R+radius)
              (< (abs (- d 1d0)) 1d-6))))))             ; internal (|R-radius|)

(test circle-ttt-three-lines-is-the-incircle
  ;; Three lines of the right triangle (0,0)-(6,0)-(0,6): picks inside each side
  ;; select the incircle, centre (r,r), r = 6 - 3*sqrt 2.
  (let* ((r  (- 6d0 (* 3d0 (sqrt 2d0))))
         (t1 (list :line 0d0 0d0 6d0 0d0 3d0 0d0))      ; x-axis
         (t2 (list :line 0d0 0d0 0d0 6d0 0d0 3d0))      ; y-axis
         (t3 (list :line 6d0 0d0 0d0 6d0 3d0 3d0))      ; hypotenuse x+y=6
         (sol (clautolisp.cador::circle-ttt-lines t1 t2 t3)))
    (is (not (null sol)))
    (is (< (abs (- r (cdr sol))) 1d-6))                 ; inradius
    (is (< (abs (- r (first (car sol)))) 1d-6))
    (is (< (abs (- r (second (car sol)))) 1d-6))))

(test command-circle-ttr-draws-the-tangent-circle
  ;; The CLAL-CIRCLE-TTR engine command: select two lines (by a point on each),
  ;; read a radius, draw the tangent circle -- the path the cadgui CIRCLE Ttr
  ;; keyword drives.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "5,0" "0,5" "2"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))
        (is (< (abs (- 2.0d0 (second c))) 1d-6)))
      (is (< (abs (- 2.0d0 (%ct-group data 40))) 1d-6)))))

(test command-circle-ttt-draws-the-inscribed-circle
  ;; CLAL-CIRCLE-TTT: three lines, no radius, the inscribed circle.
  (let ((mock (make-cador))
        (r (- 6d0 (* 3d0 (sqrt 2d0)))))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "6,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,6" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "6,0" "0,6" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttt" "3,0" "0,3" "3,3"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (is (< (abs (- r (%ct-group data 40))) 1d-6))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- r (first c))) 1d-6))
        (is (< (abs (- r (second c))) 1d-6))))))

(test command-gripedit-centre-grip-uses-the-current-pick
  ;; A circle's centre is a :MOVE grip that does NOT lie on the outline, so a
  ;; coordinate pick at the centre finds no entity -- the last-pick fallback uses
  ;; the already-selected circle (set by CLAL-PICK on the outline) so the centre
  ;; grip still stretches, moving the whole circle. This is the path the cadgui
  ;; hot-grip gesture drives for centre grips.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._clal-pick" "5,0"))        ; pick on the outline
    (clautolisp.autolisp-host:host-command mock '("._clal-gripedit" "0,0" "2,3"))  ; centre grip
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))      ; centre (0,0) -> (2,3)
        (is (< (abs (- 3.0d0 (second c))) 1d-6))))))

;;; cadgui-3 slice 3d: object-snap candidates. The grip geometry re-labelled with
;;; snap TYPEs and filtered by the OSMODE bit mask; the cadgui canvas snaps a
;;; picked point to the nearest within the aperture.

(test command-snap-points-of-a-line
  ;; A line's snaps: two endpoints (bit 1) and a midpoint (bit 2); the mask gates
  ;; which appear.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (let ((e (clautolisp.cador::cador-find-entity-by-handle
              mock (clautolisp.autolisp-runtime:autolisp-ename-value (host-entlast mock)))))
      (let ((snaps (clautolisp.cador:cador-entity-snap-points e 3)))   ; endpoint+midpoint
        (is (= 3 (length snaps)))
        (is (member '(:endpoint 0.0d0 0.0d0) snaps :test #'equal))
        (is (member '(:endpoint 10.0d0 0.0d0) snaps :test #'equal))
        (is (member '(:midpoint 5.0d0 0.0d0) snaps :test #'equal)))
      (let ((snaps (clautolisp.cador:cador-entity-snap-points e 1)))   ; endpoint only
        (is (= 2 (length snaps)))
        (is (every (lambda (s) (eq (first s) :endpoint)) snaps))))))

(test command-snap-points-of-a-circle
  ;; A circle's snaps: its centre (bit 4) and four quadrants (bit 16).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (let* ((e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value (host-entlast mock))))
           (snaps (clautolisp.cador:cador-entity-snap-points e 20)))    ; centre+quadrant
      (is (= 1 (count :center snaps :key #'first)))
      (is (= 4 (count :quadrant snaps :key #'first)))
      (is (member '(:center 0.0d0 0.0d0) snaps :test #'equal)))))

(test command-snap-points-of-an-arc
  ;; An arc's endpoints (bit 1) and midpoint (bit 2) are NOT in its grip set
  ;; (an arc grips only its centre + a radius handle) -- they come from the arc
  ;; geometry.  Start (5,0), centre (0,0), included +90 -> ends (5,0) and (0,5),
  ;; midpoint at 45 degrees ~(3.5355, 3.5355).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._arc" "5,0" "_c" "0,0" "_a" "90"))
    (let ((e (clautolisp.cador::cador-find-entity-by-handle
              mock (clautolisp.autolisp-runtime:autolisp-ename-value (host-entlast mock)))))
      (flet ((near (snaps type x y)
               (some (lambda (s)
                       (and (eq (first s) type)
                            (< (abs (- x (second s))) 1d-4)
                            (< (abs (- y (third s))) 1d-4)))
                     snaps)))
        (let ((snaps (clautolisp.cador:cador-entity-snap-points e 3)))   ; endpoint+midpoint
          (is (= 2 (count :endpoint snaps :key #'first)))
          (is (= 1 (count :midpoint snaps :key #'first)))
          (is (near snaps :endpoint 5.0d0 0.0d0))
          (is (near snaps :endpoint 0.0d0 5.0d0))
          (is (near snaps :midpoint 3.5355339d0 3.5355339d0)))
        (let ((snaps (clautolisp.cador:cador-entity-snap-points e 4)))   ; centre only
          (is (= 1 (count :center snaps :key #'first)))
          (is (= 0 (count :endpoint snaps :key #'first)))
          (is (near snaps :center 0.0d0 0.0d0)))))))

(test command-scene-snap-points-honours-osmode
  ;; cador-scene-snap-points enumerates every entity, filtered by the live OSMODE:
  ;; endpoint only -> the line's two ends; +centre -> the circle's centre too;
  ;; the disable bit (16384) -> nothing.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._circle" "20,0" "5"))
    (clautolisp.autolisp-host:host-setvar mock "OSMODE" 1)
    (let ((snaps (clautolisp.cador:cador-scene-snap-points mock)))
      (is (= 2 (length snaps)))
      (is (every (lambda (s) (eq (first s) :endpoint)) snaps)))
    (clautolisp.autolisp-host:host-setvar mock "OSMODE" 5)              ; endpoint+centre
    (is (member '(:center 20.0d0 0.0d0)
                (clautolisp.cador:cador-scene-snap-points mock) :test #'equal))
    (clautolisp.autolisp-host:host-setvar mock "OSMODE" 16384)          ; snaps off
    (is (null (clautolisp.cador:cador-scene-snap-points mock)))))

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

;;; --- external references (xrefs): XATTACH / -XREF ---------------------------

(defun %ct-write-external-dxf (path)
  "Write a one-circle drawing (centre 3,4 r 2 in model space) to PATH as DXF, for the
xref tests to attach."
  (let ((ext (make-cador)))
    (clautolisp.autolisp-host:host-command ext '("._circle" "3,4" "2"))
    (clautolisp.drawing:write-drawing
     (clautolisp.cador::cador-active-drawing ext) path :format :dxf-ascii)))

(defun %ct-write-external-with-nested-xrefs (path leaf-overlay leaf-attach)
  "Write to PATH an external drawing that OVERLAYS LEAF-OVERLAY and ATTACHES LEAF-ATTACH
(both DXF path strings), so a host attaching PATH must drop the nested overlay and keep the
nested attach."
  (let ((mid (make-cador)))
    (clautolisp.autolisp-host:host-command mid (list "._-xref" "_Overlay" leaf-overlay "0,0"))
    (clautolisp.autolisp-host:host-command mid (list "._xattach" leaf-attach "5,5"))
    (clautolisp.drawing:write-drawing
     (clautolisp.cador::cador-active-drawing mid) path :format :dxf-ascii)))

(test command-xattach-drops-a-nested-overlay-but-keeps-a-nested-attach
  ;; Attachments nest, overlays do not: when a host attaches a drawing that itself
  ;; overlays one xref and attaches another, only the nested ATTACH rides in -- the nested
  ;; overlay's insert is dropped and its dependent block is not carried.
  (uiop:with-temporary-file (:pathname leaf-o :type "dxf")
    (uiop:with-temporary-file (:pathname leaf-a :type "dxf")
      (uiop:with-temporary-file (:pathname mid :type "dxf")
        (%ct-write-external-dxf leaf-o)
        (%ct-write-external-dxf leaf-a)
        (%ct-write-external-with-nested-xrefs mid (namestring leaf-o) (namestring leaf-a))
        (let* ((host (make-cador))
               (mids (namestring mid)))
          (clautolisp.autolisp-host:host-command host (list "._xattach" mids "0,0"))
          (let* ((topname (clautolisp.cador::%xref-block-name mids))
                 (drawing (clautolisp.cador::cador-active-drawing host))
                 (inserts (remove-if-not
                           (lambda (e) (eq (clautolisp.cador::entity-handle-kind e) :insert))
                           (clautolisp.drawing:block-entities drawing topname)))
                 (overlay-dep (clautolisp.cador::%xref-dependent-name
                               topname (clautolisp.cador::%xref-block-name (namestring leaf-o))))
                 (attach-dep (clautolisp.cador::%xref-dependent-name
                              topname (clautolisp.cador::%xref-block-name (namestring leaf-a)))))
            ;; exactly one nested insert carried: the attach, not the overlay
            (is (= 1 (length inserts)))
            (is (string-equal attach-dep
                              (clautolisp.cador::%entity-group-value (first inserts) 2)))
            ;; the nested attach's dependent block was copied in; the overlay's was not
            (is (not (null (clautolisp.cador::cador-find-table-record
                            host :block-record attach-dep))))
            (is (null (clautolisp.cador::cador-find-table-record
                       host :block-record overlay-dep)))))))))

(test command-xattach-attaches-an-external-drawing-as-an-xref
  ;; XATTACH reads an external DXF and splices its model space as an xref block (BLOCK
  ;; group-70 bit 4 + group-1 path), then INSERTs it. The block holds the external
  ;; geometry and vlax IsXRef (%block-record-xref-p) reports the truth.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        ;; an INSERT references the xref block
        (is (not (null (find-if
                        (lambda (e)
                          (and (eq (clautolisp.cador::entity-handle-kind e) :insert)
                               (let ((n (clautolisp.cador::%entity-group-value e 2)))
                                 (and (stringp n) (string-equal n name)))))
                        (clautolisp.cador::%selectable-entities mock)))))
        ;; the external circle is a member of the xref block
        (is (not (null (find :circle (clautolisp.drawing:block-entities drawing name)
                             :key #'clautolisp.cador::entity-handle-kind))))
        ;; the block is flagged an xref
        (is (clautolisp.cador::%block-record-xref-p mock name))))))

(test command-xref-overlay-sets-the-overlaid-bit
  ;; -XREF Overlay sets group-70 bit 16 (overlaid) in addition to the xref bit 4.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Overlay" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (header (clautolisp.drawing:find-block
                      (clautolisp.cador::cador-active-drawing mock) name))
             (flags (cdr (assoc 70 header))))
        (is (and (integerp flags) (logtest flags 4)))     ; xref
        (is (and (integerp flags) (logtest flags 16)))))))  ; overlaid

(test command-xref-detach-removes-the-xref
  ;; -XREF Detach drops the xref's block definition / record and erases every INSERT.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let ((name (clautolisp.cador::%xref-block-name pstr)))
        (is (clautolisp.cador::%block-record-xref-p mock name))
        (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Detach" name))
        (is (not (clautolisp.cador::%block-record-xref-p mock name)))
        (is (not (find-if
                  (lambda (e)
                    (and (eq (clautolisp.cador::entity-handle-kind e) :insert)
                         (let ((n (clautolisp.cador::%entity-group-value e 2)))
                           (and (stringp n) (string-equal n name)))))
                  (clautolisp.cador::%selectable-entities mock))))))))

(defun %ct-write-external-dxf-with-layer (path)
  "Write a two-circle drawing to PATH as DXF: a circle on a named layer WALLS and a circle
on the default layer 0, for the dependent-symbol namespacing test."
  (let ((ext (make-cador)))
    (clautolisp.autolisp-host:host-command ext '("._-layer" "_Make" "WALLS" ""))
    (clautolisp.autolisp-host:host-command ext '("._circle" "3,4" "2"))   ; on WALLS (current)
    (clautolisp.autolisp-host:host-command ext '("._-layer" "_Set" "0" ""))
    (clautolisp.autolisp-host:host-command ext '("._circle" "0,0" "1"))   ; on 0
    (clautolisp.drawing:write-drawing
     (clautolisp.cador::cador-active-drawing ext) path :format :dxf-ascii)))

(test command-xattach-namespaces-dependent-symbols-and-merges-reserved
  ;; XATTACH carries the xref's non-reserved symbols into the host tables as
  ;; xrefname|symbol (dependent, group-70 bit 16) and rewrites the spliced members'
  ;; references to match; the reserved layer 0 merges (not namespaced).
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-layer p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep (clautolisp.cador::%xref-dependent-name name "WALLS"))
             (drawing (clautolisp.cador::cador-active-drawing mock))
             (members (clautolisp.drawing:block-entities drawing name))
             (layers (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 8))
                             members)))
        ;; the WALLS member is now on xrefname|WALLS; the layer-0 member stays on 0
        (is (member dep layers :test #'string-equal))
        (is (member "0" layers :test #'string-equal))
        ;; a dependent layer record xrefname|WALLS exists, flagged externally dependent
        (let ((rec (clautolisp.cador::cador-find-table-record mock :layer dep)))
          (is (not (null rec)))
          (let ((flags (cdr (assoc 70 (clautolisp.drawing:table-record-dxf rec)
                                   :test #'eql))))
            (is (and (integerp flags) (logtest flags 16)))))      ; externally dependent
        ;; the reserved layer 0 is NOT namespaced (no xrefname|0 record)
        (is (null (clautolisp.cador::cador-find-table-record
                   mock :layer (clautolisp.cador::%xref-dependent-name name "0"))))))))

(test command-xbind-binds-a-dependent-layer
  ;; -XBIND LAyer xrefname|WALLS binds the dependent layer into the drawing: the record is
  ;; renamed xrefname$0$WALLS with the externally-dependent bit (70 bit 16) cleared, the old
  ;; dependent name is gone, and the member that referenced it is rewritten.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-layer p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep (clautolisp.cador::%xref-dependent-name name "WALLS"))
             (bound (format nil "~A$0$WALLS" name))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        ;; precondition: the dependent record exists before the bind
        (is (not (null (clautolisp.cador::cador-find-table-record mock :layer dep))))
        (clautolisp.autolisp-host:host-command mock (list "._-xbind" "_LAyer" dep ""))
        ;; the bound record exists, the dependent one is gone
        (let ((rec (clautolisp.cador::cador-find-table-record mock :layer bound)))
          (is (not (null rec)))
          (is (null (clautolisp.cador::cador-find-table-record mock :layer dep)))
          ;; the externally-dependent bit (70 bit 16) is cleared on the bound record
          (let ((flags (cdr (assoc 70 (clautolisp.drawing:table-record-dxf rec) :test #'eql))))
            (is (or (null flags) (not (logtest (truncate flags) 16))))))
        ;; the member that was on xrefname|WALLS now references the bound name
        (let ((layers (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 8))
                              (clautolisp.drawing:block-entities drawing name))))
          (is (member bound layers :test #'string-equal))
          (is (not (member dep layers :test #'string-equal))))))))

(defun %ct-write-external-dxf-with-two-layers (path)
  "Write a drawing to PATH as DXF with circles on TWO named layers WALLS and DOORS plus
one on layer 0, for the XBIND '*' bind-all test."
  (let ((ext (make-cador)))
    (clautolisp.autolisp-host:host-command ext '("._-layer" "_Make" "WALLS" ""))
    (clautolisp.autolisp-host:host-command ext '("._circle" "3,4" "2"))   ; on WALLS
    (clautolisp.autolisp-host:host-command ext '("._-layer" "_Make" "DOORS" ""))
    (clautolisp.autolisp-host:host-command ext '("._circle" "6,6" "1"))   ; on DOORS
    (clautolisp.autolisp-host:host-command ext '("._-layer" "_Set" "0" ""))
    (clautolisp.autolisp-host:host-command ext '("._circle" "0,0" "1"))   ; on 0
    (clautolisp.drawing:write-drawing
     (clautolisp.cador::cador-active-drawing ext) path :format :dxf-ascii)))

(test command-xbind-bind-all-binds-every-dependent-symbol-of-a-kind
  ;; -XBIND LAyer * binds EVERY loaded dependent layer of the xref at once
  ;; (%xref-bind-all-of-kind). Both xrefname|WALLS and xrefname|DOORS become bound records
  ;; with the externally-dependent bit cleared, and the reserved layer 0 is untouched.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-two-layers p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep-walls (clautolisp.cador::%xref-dependent-name name "WALLS"))
             (dep-doors (clautolisp.cador::%xref-dependent-name name "DOORS")))
        ;; precondition: both dependent layers exist before the bind-all
        (is (not (null (clautolisp.cador::cador-find-table-record mock :layer dep-walls))))
        (is (not (null (clautolisp.cador::cador-find-table-record mock :layer dep-doors))))
        (clautolisp.autolisp-host:host-command mock (list "._-xbind" "_LAyer" "*" ""))
        ;; both dependent records are gone, bound to xrefname$0$symbol
        (is (null (clautolisp.cador::cador-find-table-record mock :layer dep-walls)))
        (is (null (clautolisp.cador::cador-find-table-record mock :layer dep-doors)))
        (is (not (null (clautolisp.cador::cador-find-table-record
                        mock :layer (format nil "~A$0$WALLS" name)))))
        (is (not (null (clautolisp.cador::cador-find-table-record
                        mock :layer (format nil "~A$0$DOORS" name)))))))))

(defun %ct-write-external-dxf-with-dimstyle (path)
  "Write a drawing to PATH as DXF with a DIMLINEAR drawn under a saved dimension style MYDIM,
so the dimension carries group 3 = MYDIM and the drawing defines that :dimstyle record -- for
the dimstyle dependent-symbol namespacing / XBIND test."
  (let ((ext (make-cador)))
    (clautolisp.autolisp-host:host-command ext '("._dimstyle" "_save" "MYDIM"))
    (clautolisp.autolisp-host:host-command ext '("._dimlinear" "0,0" "10,0" "5,3"))
    (clautolisp.drawing:write-drawing
     (clautolisp.cador::cador-active-drawing ext) path :format :dxf-ascii)))

(test command-xref-namespaces-and-xbinds-a-dependent-dimstyle
  ;; The dimension-style dependent symbol (group 3 on a DIMENSION) is namespaced at XATTACH
  ;; like layers / linetypes / styles: the spliced dimension's group 3 becomes xrefname|MYDIM
  ;; and a dependent :dimstyle record is carried in; -XBIND Dimstyle then binds it.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-dimstyle p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep (clautolisp.cador::%xref-dependent-name name "MYDIM"))
             (drawing (clautolisp.cador::cador-active-drawing mock))
             (members (clautolisp.drawing:block-entities drawing name))
             (styles (remove nil (mapcar (lambda (e)
                                           (clautolisp.cador::%entity-group-value e 3))
                                         members))))
        ;; a spliced dimension member references the namespaced dimstyle
        (is (member dep styles :test #'string-equal))
        ;; the dependent :dimstyle record was carried in, externally dependent (bit 16)
        (let ((rec (clautolisp.cador::cador-find-table-record mock :dimstyle dep)))
          (is (not (null rec)))
          (let ((flags (cdr (assoc 70 (clautolisp.drawing:table-record-dxf rec) :test #'eql))))
            (is (and (integerp flags) (logtest flags 16)))))
        ;; -XBIND Dimstyle binds it: bound record exists, dependent gone, member rewritten
        (clautolisp.autolisp-host:host-command mock (list "._-xbind" "_Dimstyle" dep ""))
        (let ((bound (format nil "~A$0$MYDIM" name)))
          (is (not (null (clautolisp.cador::cador-find-table-record mock :dimstyle bound))))
          (is (null (clautolisp.cador::cador-find-table-record mock :dimstyle dep)))
          (let ((styles2 (remove nil (mapcar (lambda (e)
                                               (clautolisp.cador::%entity-group-value e 3))
                                             (clautolisp.drawing:block-entities drawing name)))))
            (is (member bound styles2 :test #'string-equal))))))))

(defun %ct-xref-member-count (mock name)
  "The number of (non-deleted) member entities of xref block NAME in MOCK."
  (length (clautolisp.drawing:block-entities
           (clautolisp.cador::cador-active-drawing mock) name)))

(test command-xref-unload-and-reload-round-trips-the-members
  ;; -XREF Unload drops an xref's spliced geometry (it renders nothing) but keeps the
  ;; reference -- the block record, its path, and the INSERT all stay; -XREF Reload
  ;; re-reads the external file and restores the members.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let ((name (clautolisp.cador::%xref-block-name pstr)))
        (is (plusp (%ct-xref-member-count mock name)))     ; loaded by XATTACH
        (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Unload" name))
        (is (zerop (%ct-xref-member-count mock name)))     ; unloaded: no geometry
        (is (clautolisp.cador::%block-record-xref-p mock name)) ; reference kept
        ;; the INSERT of the xref survives an Unload
        (is (find-if
             (lambda (e)
               (and (eq (clautolisp.cador::entity-handle-kind e) :insert)
                    (let ((n (clautolisp.cador::%entity-group-value e 2)))
                      (and (stringp n) (string-equal n name)))))
             (clautolisp.cador::%selectable-entities mock)))
        (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Reload" name))
        (is (plusp (%ct-xref-member-count mock name)))      ; reloaded
        (is (find :circle (clautolisp.drawing:block-entities
                           (clautolisp.cador::cador-active-drawing mock) name)
                  :key #'clautolisp.cador::entity-handle-kind))))))

(test command-xref-path-repoints-the-xref-at-a-new-file
  ;; -XREF Path <name> <new-path> keeps the xref NAME but repoints it at a new file and
  ;; reloads, so its members become the new file's model space.
  (uiop:with-temporary-file (:pathname p1 :type "dxf")
    (uiop:with-temporary-file (:pathname p2 :type "dxf")
      (%ct-write-external-dxf p1)                 ; a circle
      (let ((ext (make-cador)))                   ; p2: a line
        (clautolisp.autolisp-host:host-command ext '("._line" "0,0" "5,5" ""))
        (clautolisp.drawing:write-drawing
         (clautolisp.cador::cador-active-drawing ext) p2 :format :dxf-ascii))
      (let* ((mock (make-cador))
             (p1str (namestring p1))
             (p2str (namestring p2)))
        (clautolisp.autolisp-host:host-command mock (list "._xattach" p1str "0,0"))
        (let* ((name (clautolisp.cador::%xref-block-name p1str))
               (drawing (clautolisp.cador::cador-active-drawing mock)))
          ;; starts as the circle from p1
          (is (find :circle (clautolisp.drawing:block-entities drawing name)
                    :key #'clautolisp.cador::entity-handle-kind))
          (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Path" name p2str))
          ;; now the line from p2, no circle, name unchanged, still an xref
          (is (string-equal p2str (clautolisp.cador::%xref-block-path mock name)))
          (is (find :line (clautolisp.drawing:block-entities drawing name)
                    :key #'clautolisp.cador::entity-handle-kind))
          (is (not (find :circle (clautolisp.drawing:block-entities drawing name)
                         :key #'clautolisp.cador::entity-handle-kind)))
          (is (clautolisp.cador::%block-record-xref-p mock name)))))))

(test command-xref-bind-converts-the-xref-into-an-ordinary-block
  ;; -XREF Bind turns a whole xref into a plain block: IsXRef becomes false, the external
  ;; path (group 1) is dropped, but the members and the INSERT stay.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        (is (clautolisp.cador::%block-record-xref-p mock name))     ; an xref to start
        (is (plusp (%ct-xref-member-count mock name)))
        (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Bind" name))
        (is (not (clautolisp.cador::%block-record-xref-p mock name))) ; now a plain block
        (is (null (clautolisp.cador::%xref-block-path mock name)))    ; path dropped
        (is (plusp (%ct-xref-member-count mock name)))               ; members kept
        (is (find :circle (clautolisp.drawing:block-entities drawing name)
                  :key #'clautolisp.cador::entity-handle-kind))
        ;; the INSERT of the (now bound) block survives
        (is (find-if
             (lambda (e)
               (and (eq (clautolisp.cador::entity-handle-kind e) :insert)
                    (let ((n (clautolisp.cador::%entity-group-value e 2)))
                      (and (stringp n) (string-equal n name)))))
             (clautolisp.cador::%selectable-entities mock)))))))

(test command-xref-bind-renames-dependent-symbols
  ;; A whole-xref -XREF Bind renames the xref's dependent symbols the way per-symbol XBIND
  ;; does: xrefname|WALLS / xrefname|DOORS become xrefname$0$WALLS / $0$DOORS with the
  ;; externally-dependent bit cleared, their block members are rewritten, and the reserved
  ;; layer 0 is left alone.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-two-layers p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep-walls (clautolisp.cador::%xref-dependent-name name "WALLS"))
             (dep-doors (clautolisp.cador::%xref-dependent-name name "DOORS"))
             (bound-walls (format nil "~A$0$WALLS" name))
             (bound-doors (format nil "~A$0$DOORS" name))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        ;; precondition: both dependent layers exist before the bind
        (is (not (null (clautolisp.cador::cador-find-table-record mock :layer dep-walls))))
        (is (not (null (clautolisp.cador::cador-find-table-record mock :layer dep-doors))))
        (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Bind" name))
        ;; the block is now plain and both dependent layers are bound (dependent gone)
        (is (not (clautolisp.cador::%block-record-xref-p mock name)))
        (is (null (clautolisp.cador::cador-find-table-record mock :layer dep-walls)))
        (is (null (clautolisp.cador::cador-find-table-record mock :layer dep-doors)))
        (let ((rw (clautolisp.cador::cador-find-table-record mock :layer bound-walls))
              (rd (clautolisp.cador::cador-find-table-record mock :layer bound-doors)))
          (is (not (null rw)))
          (is (not (null rd)))
          (dolist (rec (list rw rd))
            (let ((flags (cdr (assoc 70 (clautolisp.drawing:table-record-dxf rec) :test #'eql))))
              (is (or (null flags) (not (logtest (truncate flags) 16)))))))
        ;; the block members are rewritten to the bound names; the reserved layer 0 stays
        (let ((layers (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 8))
                              (clautolisp.drawing:block-entities drawing name))))
          (is (member bound-walls layers :test #'string-equal))
          (is (member bound-doors layers :test #'string-equal))
          (is (member "0" layers :test #'string-equal))
          (is (not (member dep-walls layers :test #'string-equal)))
          (is (not (member dep-doors layers :test #'string-equal))))
        ;; the reserved layer 0 was neither namespaced nor bound
        (is (null (clautolisp.cador::cador-find-table-record
                   mock :layer (format nil "~A$0$0" name))))))))

(defun %ct-write-external-dxf-with-nested-block (path)
  "Write a drawing to PATH as DXF whose model space holds an INSERT of a locally defined
block NESTBLK (one circle), so attaching it exercises the nested-block splice at XATTACH."
  (let ((ext (make-cador)))
    (clautolisp.autolisp-host:host-command ext '("._bedit" "NESTBLK"))
    (clautolisp.autolisp-host:host-command ext '("._circle" "0,0" "1"))
    (clautolisp.autolisp-host:host-command ext '("._bclose"))
    (clautolisp.autolisp-host:host-command ext '("._insert" "NESTBLK" "5,5" "1" "1" "0"))
    (clautolisp.drawing:write-drawing
     (clautolisp.cador::cador-active-drawing ext) path :format :dxf-ascii)))

(test command-xattach-splices-a-nested-block-under-the-dependent-name
  ;; XATTACH on an external drawing whose model space INSERTs a locally defined block copies
  ;; that block definition into the host under the dependent spelling xrefname|NESTBLK and
  ;; rewrites the member INSERT's group 2 to it, so the nested reference does not dangle.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-nested-block p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep (clautolisp.cador::%xref-dependent-name name "NESTBLK"))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        ;; the nested block definition is copied in under the dependent name
        (is (not (null (clautolisp.cador::cador-find-table-record mock :block-record dep))))
        (is (not (null (clautolisp.drawing:find-block drawing dep))))
        ;; the copied block carries its circle member
        (is (find :circle (clautolisp.drawing:block-entities drawing dep)
                  :key #'clautolisp.cador::entity-handle-kind))
        ;; the xref block's member INSERT now references the dependent nested-block name,
        ;; not the bare external name (which would dangle in the host)
        (let ((names (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 2))
                             (remove-if-not
                              (lambda (e) (eq (clautolisp.cador::entity-handle-kind e) :insert))
                              (clautolisp.drawing:block-entities drawing name)))))
          (is (member dep names :test #'string-equal))
          (is (not (member "NESTBLK" names :test #'string-equal))))))))

(test command-xbind-binds-a-dependent-block
  ;; -XBIND Block xrefname|NESTBLK binds a nested dependent block: the record AND the live
  ;; block definition are renamed xrefname$0$NESTBLK (bit 16 cleared), the dependent spelling
  ;; is gone from both the table and the block table, and the member INSERT is rewritten.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-nested-block p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep (clautolisp.cador::%xref-dependent-name name "NESTBLK"))
             (bound (format nil "~A$0$NESTBLK" name))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        ;; precondition: the dependent block exists as record AND live definition
        (is (not (null (clautolisp.cador::cador-find-table-record mock :block-record dep))))
        (is (not (null (clautolisp.drawing:find-block drawing dep))))
        (clautolisp.autolisp-host:host-command mock (list "._-xbind" "_Block" dep ""))
        ;; the bound block exists as record; the dependent record is gone, bit 16 cleared
        (let ((rec (clautolisp.cador::cador-find-table-record mock :block-record bound)))
          (is (not (null rec)))
          (is (null (clautolisp.cador::cador-find-table-record mock :block-record dep)))
          (let ((flags (cdr (assoc 70 (clautolisp.drawing:table-record-dxf rec) :test #'eql))))
            (is (or (null flags) (not (logtest (truncate flags) 16))))))
        ;; the live block definition moved to the bound name and kept its circle member
        (is (not (null (clautolisp.drawing:find-block drawing bound))))
        (is (null (clautolisp.drawing:find-block drawing dep)))
        (is (find :circle (clautolisp.drawing:block-entities drawing bound)
                  :key #'clautolisp.cador::entity-handle-kind))
        ;; the bound block's live header has the externally-dependent bit cleared
        (let ((flags (cdr (assoc 70 (clautolisp.drawing:find-block drawing bound) :test #'eql))))
          (is (or (null flags) (not (logtest (truncate flags) 16)))))
        ;; the main xref block's member INSERT now references the bound nested-block name
        (let ((names (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 2))
                             (remove-if-not
                              (lambda (e) (eq (clautolisp.cador::entity-handle-kind e) :insert))
                              (clautolisp.drawing:block-entities drawing name)))))
          (is (member bound names :test #'string-equal))
          (is (not (member dep names :test #'string-equal))))))))

(test command-xref-bind-also-binds-a-nested-block
  ;; Whole-xref -XREF Bind now binds a nested dependent block too (the block kind joined the
  ;; -XBIND set at 2.5.303): after Bind, the nested block is a plain local block
  ;; xrefname$0$NESTBLK with the circle member and its INSERT rewritten.
  (uiop:with-temporary-file (:pathname p :type "dxf")
    (%ct-write-external-dxf-with-nested-block p)
    (let* ((mock (make-cador))
           (pstr (namestring p)))
      (clautolisp.autolisp-host:host-command mock (list "._xattach" pstr "0,0"))
      (let* ((name (clautolisp.cador::%xref-block-name pstr))
             (dep (clautolisp.cador::%xref-dependent-name name "NESTBLK"))
             (bound (format nil "~A$0$NESTBLK" name))
             (drawing (clautolisp.cador::cador-active-drawing mock)))
        (clautolisp.autolisp-host:host-command mock (list "._-xref" "_Bind" name))
        ;; main block is plain, nested block bound to a local name with its member kept
        (is (not (clautolisp.cador::%block-record-xref-p mock name)))
        (is (not (null (clautolisp.drawing:find-block drawing bound))))
        (is (null (clautolisp.drawing:find-block drawing dep)))
        (is (find :circle (clautolisp.drawing:block-entities drawing bound)
                  :key #'clautolisp.cador::entity-handle-kind))
        (let ((names (mapcar (lambda (e) (clautolisp.cador::%entity-group-value e 2))
                             (remove-if-not
                              (lambda (e) (eq (clautolisp.cador::entity-handle-kind e) :insert))
                              (clautolisp.drawing:block-entities drawing name)))))
          (is (member bound names :test #'string-equal))
          (is (not (member dep names :test #'string-equal))))))))


;;; --- block editor: BEDIT / BCLOSE / BSAVE / REFEDIT / REFCLOSE --------------

(test command-bedit-draws-into-the-block-not-model-space
  ;; BEDIT on a new name creates the block and redirects draws into it; BCLOSE
  ;; (Save default) commits. The geometry lands in the block, not model space.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "MYBLK"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,1" ""))
    (clautolisp.autolisp-host:host-command mock '("._circle" "2,2" "1"))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (let ((kinds (mapcar #'clautolisp.drawing:entity-handle-kind
                         (clautolisp.cador::%block-member-entities mock "MYBLK"))))
      (is (= 2 (length kinds)))
      (is (not (null (member :line kinds))))
      (is (not (null (member :circle kinds)))))
    ;; nothing leaked into model space
    (is (null (clautolisp.cador::%selectable-entities mock)))))

(test command-bedit-redefinition-propagates-to-references
  ;; A reference renders the block's CURRENT members, so adding geometry in BEDIT
  ;; propagates to every INSERT of the block automatically.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "B2"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.autolisp-host:host-command mock '("._insert" "B2" "5,5" "1" "1" "0"))
    (is (= 1 (length (clautolisp.cador::%block-member-entities mock "B2"))))
    ;; redefine: add a circle
    (clautolisp.autolisp-host:host-command mock '("._bedit" "B2"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "1"))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (is (= 2 (length (clautolisp.cador::%block-member-entities mock "B2"))))
    ;; the INSERT still references B2 (and now draws two members)
    (is (not (null (find-if
                    (lambda (e)
                      (and (eq (clautolisp.drawing:entity-handle-kind e) :insert)
                           (let ((n (clautolisp.cador::%entity-group-value e 2)))
                             (and (stringp n) (string-equal n "B2")))))
                    (clautolisp.cador::%selectable-entities mock)))))))

(test command-bclose-discard-reverts-to-the-snapshot
  ;; BCLOSE Discard drops the members drawn during the session and restores the
  ;; block to what it held at BEDIT.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "B3"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (is (= 1 (length (clautolisp.cador::%block-member-entities mock "B3"))))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "B3"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "1"))
    (clautolisp.autolisp-host:host-command mock '("._bclose" "_Discard"))
    (let ((members (clautolisp.cador::%block-member-entities mock "B3")))
      (is (= 1 (length members)))
      (is (eq :line (clautolisp.drawing:entity-handle-kind (first members)))))))

(test command-refedit-edits-the-picked-references-block
  ;; REFEDIT picks an INSERT and edits its block in place; REFCLOSE commits.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "B4"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.autolisp-host:host-command mock '("._insert" "B4" "0,0" "1" "1" "0"))
    (let ((ins (host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock (list "._refedit" ins))
      (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "1"))
      (clautolisp.autolisp-host:host-command mock '("._refclose"))
      (is (= 2 (length (clautolisp.cador::%block-member-entities mock "B4")))))))

(test command-bedit-attdef-authoring-lands-in-the-block-and-instantiates
  ;; Attribute-definition authoring inside BEDIT: an ATTDEF entered while editing the
  ;; block lands in the block (not model space), and a later INSERT of that block
  ;; materialises one ATTRIB per non-constant attribute (ATTREQ on), with the value
  ;; given on the INSERT line.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "ATB"))
    (clautolisp.autolisp-host:host-command
     mock '("._attdef" "SIZE" "Size?" "M" "0,0" "1" "0"))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    ;; the ATTDEF is a member of the block, nothing leaked to model space
    (let ((attdefs (clautolisp.cador::%block-attdefs mock "ATB")))
      (is (= 1 (length attdefs)))
      (is (string-equal "SIZE" (clautolisp.cador::%entity-group-value (first attdefs) 2))))
    (is (null (clautolisp.cador::%selectable-entities mock)))
    ;; insert it with a value for the attribute -> an ATTRIB subentity in model space
    ;; (ATTRIBs are subentities, excluded from %selectable-entities, so walk the drawing)
    (clautolisp.autolisp-host:host-command mock '("._insert" "ATB" "5,5" "1" "1" "0" "L"))
    (let ((attribs '()))
      (clautolisp.drawing:map-entities
       (lambda (e) (when (eq (clautolisp.drawing:entity-handle-kind e) :attrib)
                     (push e attribs)))
       (clautolisp.cador::cador-active-drawing mock))
      (is (= 1 (length attribs)))
      (is (string-equal "L" (clautolisp.cador::%entity-group-value (first attribs) 1))))))

(test command-refset-adds-a-model-space-object-to-the-working-set
  ;; REFSET Add moves a model-space object into the edited block: it becomes a member
  ;; (the working set grows) and leaves model space.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "2,0" ""))
    (let ((line (host-entlast mock)))
      (clautolisp.autolisp-host:host-command mock '("._bedit" "WS1"))
      (clautolisp.autolisp-host:host-command mock (list "._refset" "_a" line))
      (clautolisp.autolisp-host:host-command mock '("._bclose"))
      (is (= 1 (length (clautolisp.cador::%block-member-entities mock "WS1"))))
      (is (null (clautolisp.cador::%selectable-entities mock))))))

(test command-refset-removes-a-member-to-model-space
  ;; REFSET Remove moves one of the block's members back out to model space.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "WS2"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (let* ((member (first (clautolisp.cador::%block-member-entities mock "WS2")))
           (ename (clautolisp.cador::handle->ename
                   mock (clautolisp.drawing:entity-handle-id member))))
      (is (= 1 (length (clautolisp.cador::%block-member-entities mock "WS2"))))
      (clautolisp.autolisp-host:host-command mock (list "._refset" "_r" ename))
      (clautolisp.autolisp-host:host-command mock '("._bclose"))
      (is (= 0 (length (clautolisp.cador::%block-member-entities mock "WS2"))))
      (is (= 1 (length (clautolisp.cador::%selectable-entities mock)))))))

;;; --- dynamic blocks: model + vlax truth + linear-move round-trip -----------

(test command-dynamic-block-round-trips-a-linear-move
  ;; A linear parameter + a move action: instantiating with a property value produces
  ;; an anonymous *U representation whose selected member is translated by it.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYN"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYN"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN" '(("D" . 5.0d0))))
           (members (clautolisp.cador::%block-member-entities mock rep)))
      (is (= 1 (length members)))
      (let* ((line (first members))
             (p1 (clautolisp.cador::%entity-group-value line 10))
             (p2 (clautolisp.cador::%entity-group-value line 11)))
        (is (< (abs (- (first p1) 5.0d0)) 1d-6))    ; start 0 -> 5
        (is (< (abs (- (first p2) 6.0d0)) 1d-6))))))  ; end 1 -> 6

(test command-clal-dynblock-authors-and-instantiates-a-dynamic-block
  ;; The user-facing authoring path: CLAL-DYNBLOCK marks a block dynamic from descriptor
  ;; strings and CLAL-DYNINSERT instantiates it.  A linear D + move on member 0,
  ;; instantiated at D=5, moves the base line 0,0->1,0 to 5,0->6,0.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNC"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.autolisp-host:host-command
     mock
     (list "._clal-dynblock" "DYNC"
           "((:name \"D\" :type :linear :base 0.0 :value 0.0 :direction (1.0 0.0)))"
           "((:type :move :parameter \"D\" :selection (0)))"))
    (is (clautolisp.cador::%block-record-dynamic-p mock "DYNC"))
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "DYNC" "((\"D\" . 5.0))" "0" "0"))
    (let* ((ins (host-entlast mock))
           (e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep (clautolisp.cador::%entity-group-value e 2))
           (members (clautolisp.cador::%block-member-entities mock rep)))
      (is (= 1 (length members)))
      (let* ((line (first members))
             (p1 (clautolisp.cador::%entity-group-value line 10))
             (p2 (clautolisp.cador::%entity-group-value line 11)))
        (is (< (abs (- (first p1) 5.0d0)) 1d-6))      ; start 0 -> 5
        (is (< (abs (- (first p2) 6.0d0)) 1d-6)))      ; end 1 -> 6
      ;; a malformed descriptor is a no-op (no error), leaving a fresh block non-dynamic
      (clautolisp.autolisp-host:host-command mock '("._bedit" "DYND"))
      (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
      (clautolisp.autolisp-host:host-command mock '("._bclose"))
      (clautolisp.autolisp-host:host-command
       mock (list "._clal-dynblock" "DYND" "((:name" "oops"))   ; unbalanced sexp
      (is (not (clautolisp.cador::%block-record-dynamic-p mock "DYND"))))))

(test command-dynamic-block-round-trips-a-rotate
  ;; A rotation parameter + a rotate action: instantiating with a property value rotates
  ;; the selected member about the parameter's location by (value - base) degrees.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNR"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "2,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNR"
     :parameters (list (list :name "R" :type :rotation :base 0.0d0 :value 0.0d0
                             :location '(0.0d0 0.0d0)))
     :actions (list (list :type :rotate :parameter "R" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNR" '(("R" . 90.0d0))))
           (members (clautolisp.cador::%block-member-entities mock rep)))
      (is (= 1 (length members)))
      (let* ((line (first members))
             (p1 (clautolisp.cador::%entity-group-value line 10))
             (p2 (clautolisp.cador::%entity-group-value line 11)))
        ;; 90 deg about the origin: (1,0) -> (0,1), (2,0) -> (0,2)
        (is (< (abs (- (first p1) 0.0d0)) 1d-6))
        (is (< (abs (- (second p1) 1.0d0)) 1d-6))
        (is (< (abs (- (first p2) 0.0d0)) 1d-6))
        (is (< (abs (- (second p2) 2.0d0)) 1d-6))))))

(test command-dynamic-block-round-trips-a-flip
  ;; A flip parameter + a flip action: in the flipped state the selected member is
  ;; mirrored about the parameter's reflection line; in the base state it is unchanged.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNF"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "3,2" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNF"
     :parameters (list (list :name "F" :type :flip :base 0 :value 0
                             :axis-point '(0.0d0 0.0d0) :axis-direction '(0.0d0 1.0d0)))
     :actions (list (list :type :flip :parameter "F" :selection '(0))))
    ;; base state (0): unchanged
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNF" '(("F" . 0))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10)))
      (is (< (abs (- (first p1) 1.0d0)) 1d-6)))
    ;; flipped about the Y axis (x = 0): (1,0)-(3,2) -> (-1,0)-(-3,2)
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNF" '(("F" . 1))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) -1.0d0)) 1d-6))
      (is (< (abs (- (second p1) 0.0d0)) 1d-6))
      (is (< (abs (- (first p2) -3.0d0)) 1d-6))
      (is (< (abs (- (second p2) 2.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-a-scale
  ;; A linear-scale parameter + a scale action: instantiating with a property value scales
  ;; the selected member about the parameter's location by value / base (points and the
  ;; size group 40).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNS"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "2,0" "1"))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNS"
     :parameters (list (list :name "S" :type :linear-scale :base 1.0d0 :value 1.0d0
                             :location '(0.0d0 0.0d0)))
     :actions (list (list :type :scale :parameter "S" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNS" '(("S" . 2.0d0))))
           (circle (first (clautolisp.cador::%block-member-entities mock rep)))
           (c (clautolisp.cador::%entity-group-value circle 10))
           (r (clautolisp.cador::%entity-group-value circle 40)))
      ;; factor 2 about the origin: centre 2,0 -> 4,0 ; radius 1 -> 2
      (is (< (abs (- (first c) 4.0d0)) 1d-6))
      (is (< (abs (- (second c) 0.0d0)) 1d-6))
      (is (< (abs (- r 2.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-an-array
  ;; A linear parameter + an array action: instantiating with a property value adds
  ;; floor((value - base) / spacing) copies of the selected member along the direction.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNA"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "1"))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNA"
     :parameters (list (list :name "A" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :array :parameter "A" :selection '(0) :spacing 5.0d0)))
    ;; value 15, spacing 5 -> 3 copies at x = 5, 10, 15, plus the original at x = 0
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNA" '(("A" . 15.0d0))))
           (members (clautolisp.cador::%block-member-entities mock rep))
           (xs (sort (mapcar (lambda (e) (first (clautolisp.cador::%entity-group-value e 10)))
                             members)
                     #'<)))
      (is (= 4 (length members)))
      (is (every (lambda (a b) (< (abs (- a b)) 1d-6)) xs '(0.0d0 5.0d0 10.0d0 15.0d0))))))

(test command-dynamic-block-lookup-table-drives-another-parameter
  ;; A lookup parameter whose value selects a table row that drives another parameter: the
  ;; lookup pre-sets "D", which a move action then applies -- so picking the lookup value
  ;; chooses a configuration.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNL"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0))
                       (list :name "Size" :type :lookup :value "Small"
                             :table '(("Small" ("D" . 2.0d0)) ("Large" ("D" . 8.0d0)))))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    ;; Size Large -> the table sets D = 8 -> the member is moved 8 along X
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNL" '(("Size" . "Large"))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10)))
      (is (< (abs (- (first p1) 8.0d0)) 1d-6)))
    ;; Size Small -> D = 2
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNL" '(("Size" . "Small"))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10)))
      (is (< (abs (- (first p1) 2.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-a-stretch
  ;; A linear parameter + a stretch action: only the member points inside the stretch
  ;; frame move, so a line with one endpoint in the frame is stretched, not moved.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNT"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNT"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :stretch :parameter "D" :selection '(0)
                          :frame '(5.0d0 -1.0d0 15.0d0 1.0d0))))
    ;; value 3: the right endpoint (10,0) is in the frame -> (13,0); (0,0) is outside -> stays
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNT" '(("D" . 3.0d0))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) 0.0d0)) 1d-6))     ; start stays at 0
      (is (< (abs (- (first p2) 13.0d0)) 1d-6)))))  ; end 10 -> 13

(test command-dynamic-block-round-trips-a-point-move
  ;; A point parameter + a move action: the grip is free in X and Y, so instantiating
  ;; with a 2D property value translates the selected member by (value - base).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNP"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNP"
     :parameters (list (list :name "P" :type :point :base '(0.0d0 0.0d0)
                             :value '(0.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "P" :selection '(0))))
    ;; value (3,4): both endpoints translate by (3,4)
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block
                 mock "DYNP" '(("P" . (3.0d0 4.0d0)))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) 3.0d0)) 1d-6))     ; (0,0) -> (3,4)
      (is (< (abs (- (second p1) 4.0d0)) 1d-6))
      (is (< (abs (- (first p2) 4.0d0)) 1d-6))     ; (1,0) -> (4,4)
      (is (< (abs (- (second p2) 4.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-a-polar-move
  ;; A polar parameter + a move action: the grip point is (distance angle), angle in
  ;; degrees; the move is polar(value) - polar(base). base (10 @ 0deg) = (10,0); value
  ;; (10 @ 90deg) = (0,10); displacement = (-10,10).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNPOL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNPOL"
     :parameters (list (list :name "Q" :type :polar :base-distance 10.0d0 :base-angle 0.0d0
                             :value '(10.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "Q" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block
                 mock "DYNPOL" '(("Q" . (10.0d0 90.0d0)))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) -10.0d0)) 1d-6))   ; (0,0) -> (-10,10)
      (is (< (abs (- (second p1) 10.0d0)) 1d-6))
      (is (< (abs (- (first p2) -9.0d0)) 1d-6))    ; (1,0) -> (-9,10)
      (is (< (abs (- (second p2) 10.0d0)) 1d-6)))))

(test command-dynamic-block-vlax-reports-truth
  ;; IsDynamicBlock is true for a dynamic block (base or representation) and false for a
  ;; plain block; EffectiveName of a *U representation is its dynamic parent.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYN2"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYN2"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    (is (clautolisp.cador::%block-record-dynamic-p mock "DYN2"))
    (is (not (clautolisp.cador::%block-record-dynamic-p mock "NOPE")))
    ;; the AutoCAD.Block object reports IsDynamicBlock
    (let ((obj (clautolisp.cador::%block-object mock "DYN2")))
      (is (gethash "IsDynamicBlock" (clautolisp.cador::cador-com-object-properties obj))))
    (let ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN2" '(("D" . 3.0d0)))))
      (is (clautolisp.cador::%block-record-dynamic-p mock rep))
      (is (string-equal "DYN2" (clautolisp.cador::%block-effective-name mock rep)))
      ;; a non-representation block's effective name is itself
      (is (string-equal "DYN2" (clautolisp.cador::%block-effective-name mock "DYN2"))))))

(test command-dynamic-block-properties-report-instantiated-values
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYN3"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYN3"
     :parameters (list (list :name "D" :type :linear :base 2.0d0 :value 2.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions nil)
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN3" '(("D" . 7.0d0))))
           (props (clautolisp.cador::%dynamic-block-properties mock rep)))
      (is (= 1 (length props)))
      (is (string-equal "D" (car (first props))))
      (is (< (abs (- (cdr (first props)) 7.0d0)) 1d-6)))))

(test command-dynamic-block-visibility-state-hides-members
  ;; A visibility parameter + a visibility action: members are visible by default; in a
  ;; state that lists a member as hidden, instantiating drops it from the *U representation.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "DYNV"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))   ; member 0
    (clautolisp.autolisp-host:host-command mock '("._circle" "3,3" "1"))      ; member 1
    (clautolisp.autolisp-host:host-command mock '("._line" "5,5" "6,6" ""))   ; member 2
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNV"
     :parameters (list (list :name "V" :type :visibility :states '("S1" "S2") :value "S1"))
     :actions (list (list :type :visibility :parameter "V" :hidden '(("S2" . (1))))))
    ;; state S1 hides nothing: all three members present
    (let* ((rep1 (clautolisp.cador::%instantiate-dynamic-block mock "DYNV" '(("V" . "S1"))))
           (m1 (clautolisp.cador::%block-member-entities mock rep1)))
      (is (= 3 (length m1)))
      (is (find :circle m1 :key #'clautolisp.cador::entity-handle-kind)))
    ;; state S2 hides member 1 (the circle): only the two lines remain
    (let* ((rep2 (clautolisp.cador::%instantiate-dynamic-block mock "DYNV" '(("V" . "S2"))))
           (m2 (clautolisp.cador::%block-member-entities mock rep2)))
      (is (= 2 (length m2)))
      (is (not (find :circle m2 :key #'clautolisp.cador::entity-handle-kind)))
      (is (every (lambda (e) (eq :line (clautolisp.cador::entity-handle-kind e))) m2)))))

;;; --- layouts: the LAYOUT command over the live layout table ----------------

(test command-layout-new-set-rename-delete-manage-the-table
  ;; The live layout table (deferred-cadgui-layouts-plotting item 1/2): a fresh drawing has
  ;; the default Model + Layout1; LAYOUT New / Set / Rename / Delete manage the paper layouts
  ;; and keep CTAB in step, and Model is protected.
  (let ((mock (make-cador)))
    ;; default: host-layout-names is the paper layouts only -> ("Layout1")
    (is (equal '("Layout1") (clautolisp.autolisp-host:host-layout-names mock)))
    ;; New adds a paper layout with a fresh *Paper_Space<n> block (Layout1 holds *Paper_Space)
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plan"))
    (is (equal '("Layout1" "Plan") (clautolisp.autolisp-host:host-layout-names mock)))
    (is (string-equal "*Paper_Space0"
                      (getf (clautolisp.cador::%layout-record-for-name mock "Plan") :block)))
    ;; a new layout gets a live ACAD_LAYOUT object, so its block record's 340 resolves
    (let ((lh (clautolisp.cador::%named-object-handle mock "ACAD_LAYOUT" "Plan"))
          (rec (clautolisp.cador::cador-find-table-record mock :block-record "*Paper_Space0")))
      (is (not (null lh)))
      (is (equal lh (cdr (assoc 340 (clautolisp.cador::%block-record-extras mock rec))))))
    ;; Set makes it current (CTAB)
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "Plan"))
    (is (string-equal "Plan" (clautolisp.cador::%layout-ctab mock)))
    ;; Rename, and CTAB follows the rename
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_r" "Plan" "Site"))
    (is (equal '("Layout1" "Site") (clautolisp.autolisp-host:host-layout-names mock)))
    (is (string-equal "Site" (clautolisp.cador::%layout-ctab mock)))
    ;; the ACAD_LAYOUT object was re-keyed: resolves under the new name, not the old
    (is (null (clautolisp.cador::%named-object-handle mock "ACAD_LAYOUT" "Plan")))
    (is (clautolisp.cador::%named-object-handle mock "ACAD_LAYOUT" "Site"))
    ;; Delete removes it; CTAB falls back to Model, and the paper block + object are gone
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_d" "Site"))
    (is (equal '("Layout1") (clautolisp.autolisp-host:host-layout-names mock)))
    (is (string-equal "Model" (clautolisp.cador::%layout-ctab mock)))
    (is (null (clautolisp.cador::cador-find-table-record mock :block-record "*Paper_Space0")))
    (is (null (clautolisp.cador::%named-object-handle mock "ACAD_LAYOUT" "Site")))
    ;; Model is protected from deletion
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_d" "Model"))
    (is (clautolisp.cador::%layout-record-for-name mock "Model"))))

(test command-layout-copy-duplicates-settings-and-geometry
  ;; deferred-cadgui-layouts-plotting item 2: LAYOUT Copy SRC NEW duplicates a layout --
  ;; a fresh paper-space block, a live ACAD_LAYOUT object, and a copy of SRC's paper-space
  ;; geometry.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plan"))
    (let* ((drawing (clautolisp.cador::cador-active-drawing mock))
           (src-block (getf (clautolisp.cador::%layout-record-for-name mock "Plan") :block)))
      ;; put a circle in Plan's paper-space block
      (clautolisp.drawing:add-entity
       drawing (list (cons 0 "CIRCLE") (cons 8 "0") (cons 10 (list 1.0d0 2.0d0 0.0d0))
                     (cons 40 3.0d0))
       :block src-block)
      ;; copy Plan -> Plan2
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_c" "Plan" "Plan2"))
      ;; Plan2 is now a paper layout with its own fresh block and a live ACAD_LAYOUT object
      (is (equal '("Layout1" "Plan" "Plan2") (clautolisp.autolisp-host:host-layout-names mock)))
      (let ((new-block (getf (clautolisp.cador::%layout-record-for-name mock "Plan2") :block)))
        (is (stringp new-block))
        (is (not (string-equal new-block src-block)))
        (is (not (null (clautolisp.cador::%named-object-handle mock "ACAD_LAYOUT" "Plan2"))))
        ;; the circle was copied into Plan2's paper-space block
        (is (find :circle (clautolisp.drawing:block-entities drawing new-block)
                  :key #'clautolisp.cador::entity-handle-kind)))
      ;; copying refuses Model and a name that already exists
      (is (null (clautolisp.cador::%layout-copy mock "Model" "FromModel")))
      (is (null (clautolisp.cador::%layout-copy mock "Plan" "Plan2"))))))

(test command-pagesetup-edits-the-live-plot-settings-model
  ;; deferred-cadgui-layouts-plotting item 6: PAGESETUP edits a layout's live AcDbPlotSettings
  ;; model (the ACAD_LAYOUT object), round-tripping through the stored group codes.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plot1"))
    (clautolisp.autolisp-host:host-command
     mock '("._-pagesetup" "Plot1" "_device" "DWG To PDF.pc3" "_paper" "ISO_A4"
            "_units" "_millimeters" "_rotation" "90" "_scale" "1" "2" "_name" "A4-PDF"))
    (let ((ps (clautolisp.cador::%layout-plot-settings mock "Plot1")))
      (is (not (null ps)))
      (is (equal "A4-PDF" (cdr (assoc 1 ps))))           ; page setup name
      (is (equal "DWG To PDF.pc3" (cdr (assoc 2 ps))))   ; plot device
      (is (equal "ISO_A4" (cdr (assoc 4 ps))))           ; paper size
      (is (eql 1 (cdr (assoc 72 ps))))                   ; millimetres
      (is (eql 1 (cdr (assoc 73 ps))))                   ; 90 degrees
      (is (< (abs (- (cdr (assoc 142 ps)) 1.0d0)) 1d-9)) ; custom scale numerator
      (is (< (abs (- (cdr (assoc 143 ps)) 2.0d0)) 1d-9))))) ; custom scale denominator

(test command-pagesetup-dot-targets-the-current-layout
  ;; PAGESETUP "." edits the current layout (CTAB).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plot2"))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "Plot2"))
    (clautolisp.autolisp-host:host-command mock '("._pagesetup" "." "_paper" "ANSI_B"))
    (let ((ps (clautolisp.cador::%layout-plot-settings mock "Plot2")))
      (is (equal "ANSI_B" (cdr (assoc 4 ps)))))
    ;; an unknown layout is a safe no-op (no error, nothing changed)
    (is (null (clautolisp.cador::%layout-plot-settings mock "NoSuchLayout")))))

(test command-mspace-pspace-model-retarget-entity-creation
  ;; deferred-cadgui-layouts-plotting item 3: MSPACE / PSPACE / MODEL choose the active space,
  ;; and the active space re-targets where a drawn entity lands (not a bare sysvar toggle).
  (let ((mock (make-cador))
        (drawing nil))
    (setf drawing (clautolisp.cador::cador-active-drawing mock))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plan"))
    ;; Set Plan current -> TILEMODE 0, paper space active (PSPACE): a drawn line lands in the
    ;; layout's paper-space block, not model space.
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "Plan"))
    (is (= 0 (clautolisp.cador::cador-tilemode mock)))
    (is (= 1 (clautolisp.cador::cador-current-viewport-id mock)))     ; CVPORT 1 in paper
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (is (= 1 (length (clautolisp.drawing:block-entities drawing "*Paper_Space0"))))
    ;; MSPACE: model space active -> CVPORT 2, and a drawn line does NOT grow the paper block.
    (clautolisp.autolisp-host:host-command mock '("._mspace"))
    (is (= 2 (clautolisp.cador::cador-current-viewport-id mock)))
    (clautolisp.autolisp-host:host-command mock '("._line" "2,2" "3,3" ""))
    (is (= 1 (length (clautolisp.drawing:block-entities drawing "*Paper_Space0"))))
    ;; PSPACE: paper space active again -> CVPORT 1, the paper block grows.
    (clautolisp.autolisp-host:host-command mock '("._pspace"))
    (is (= 1 (clautolisp.cador::cador-current-viewport-id mock)))
    (clautolisp.autolisp-host:host-command mock '("._line" "4,4" "5,5" ""))
    (is (= 2 (length (clautolisp.drawing:block-entities drawing "*Paper_Space0"))))
    ;; MODEL: back to the Model tab (TILEMODE 1, CTAB Model) -> a drawn line goes to model
    ;; space, not the paper block.
    (clautolisp.autolisp-host:host-command mock '("._model"))
    (is (string-equal "Model" (clautolisp.cador::%layout-ctab mock)))
    (is (= 1 (clautolisp.cador::cador-tilemode mock)))
    (clautolisp.autolisp-host:host-command mock '("._line" "6,6" "7,7" ""))
    (is (= 2 (length (clautolisp.drawing:block-entities drawing "*Paper_Space0"))))))

(test command-mview-creates-a-floating-viewport-entity
  ;; deferred-cadgui-layouts-plotting item 4: MVIEW with two corners creates one AcDbViewport
  ;; entity in the current layout's paper-space block. Measured AutoCAD 2022 (pfenny) +
  ;; BricsCAD V26 (thalassa), 2026-12-23: both number an MVIEW viewport from 3 (the sheet (1)
  ;; and the auto floating viewport (2) are reserved) with 10 at the corner midpoint and
  ;; 40/41 the width/height. The status (68) and (vports) ORDER diverge; AutoCAD 2022 is
  ;; normative, so the default (strict) follows it: 68 = the active floating viewport (2), and
  ;; (vports) lists the floating viewports newest-first (descending): (1)(3)(2). The base flag
  ;; (90) is COMMON = 819296 (grid off, both products; GRIDMODE toggles bit #x200, measured
  ;; 2026-12-25 -- see deferred-cadgui-viewport-flag-grid-artifact).
  (let ((mock (make-cador))
        (drawing nil))
    (setf drawing (clautolisp.cador::cador-active-drawing mock))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plan"))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "Plan"))
    (clautolisp.autolisp-host:host-command mock '("._mview" "10,10" "110,70"))
    (let ((members (clautolisp.drawing:block-entities drawing "*Paper_Space0")))
      (is (= 1 (length members)))
      (let ((vp (first members)))
        (is (eq :viewport (clautolisp.drawing:entity-handle-kind vp)))
        (is (eql 3 (clautolisp.cador::%entity-group-value vp 69)))     ; floating vp id (both)
        (is (eql 2 (clautolisp.cador::%entity-group-value vp 68)))     ; status = active vp (AutoCAD)
        (is (eql 819296 (clautolisp.cador::%entity-group-value vp 90))); base flag (grid off, common)
        (is (< (abs (- 100.0d0 (clautolisp.cador::%entity-group-value vp 40))) 1d-6)) ; width
        (is (< (abs (- 60.0d0 (clautolisp.cador::%entity-group-value vp 41))) 1d-6))  ; height
        (let ((center (clautolisp.cador::%entity-group-value vp 10)))
          (is (< (abs (- 60.0d0 (first center))) 1d-6))               ; midpoint x
          (is (< (abs (- 40.0d0 (second center))) 1d-6)))))           ; midpoint y
    ;; (vports) lists the sheet (1), then the floating viewports newest-first under the
    ;; normative AutoCAD order: ((1 ...) (3 (10 10) (110 70)) (2 ...)).
    (let ((vports (clautolisp.autolisp-host:host-viewports mock)))
      (is (= 3 (length vports)))
      (is (eql 1 (first (first vports))))
      (is (eql 3 (first (second vports))))
      (is (eql 2 (first (third vports))))
      (let ((v3 (second vports)))
        (is (< (abs (- 10.0d0 (first (second v3)))) 1d-6))   ; llx = cx - w/2
        (is (< (abs (- 10.0d0 (second (second v3)))) 1d-6))  ; lly = cy - h/2
        (is (< (abs (- 110.0d0 (first (third v3)))) 1d-6))   ; urx = cx + w/2
        (is (< (abs (- 70.0d0 (second (third v3)))) 1d-6)))) ; ury = cy + h/2
    ;; a second MVIEW gets the next viewport number
    (clautolisp.autolisp-host:host-command mock '("._mview" "0,0" "50,50"))
    (is (= 2 (length (clautolisp.drawing:block-entities drawing "*Paper_Space0"))))
    ;; on the Model tab MVIEW is a no-op (no paper-space viewport created)
    (clautolisp.autolisp-host:host-command mock '("._model"))
    (clautolisp.autolisp-host:host-command mock '("._mview" "1,1" "2,2"))
    (is (= 2 (length (clautolisp.drawing:block-entities drawing "*Paper_Space0")))))
  ;; Under a BricsCAD dialect the deviant vendor value applies to the status: 68 = the
  ;; viewport's own id, and (vports) lists the floating viewports ASCENDING: (1)(2)(3)
  ;; (BricsCAD V26, thalassa 2026-12-23). The base flag (90) is the same common grid-off
  ;; 819296 as under AutoCAD.
  (let ((mock (make-cador))
        (drawing nil)
        (session (clautolisp.autolisp-runtime:evaluation-context-session
                  (clautolisp.autolisp-runtime:current-evaluation-context))))
    (setf drawing (clautolisp.cador::cador-active-drawing mock))
    (unwind-protect
         (progn
           (clautolisp.autolisp-runtime:set-runtime-session-dialect
            session (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad))
           (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plan"))
           (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "Plan"))
           (clautolisp.autolisp-host:host-command mock '("._mview" "10,10" "110,70"))
           (let ((vp (first (clautolisp.drawing:block-entities drawing "*Paper_Space0"))))
             (is (eql 3 (clautolisp.cador::%entity-group-value vp 69)))      ; id (both)
             (is (eql 3 (clautolisp.cador::%entity-group-value vp 68)))      ; status = id (BricsCAD)
             (is (eql 819296 (clautolisp.cador::%entity-group-value vp 90))))  ; base flag (grid off, common)
           (let ((vports (clautolisp.autolisp-host:host-viewports mock)))
             (is (= 3 (length vports)))
             (is (eql 1 (first (first vports))))
             (is (eql 2 (first (second vports))))    ; ascending: 1, 2, 3
             (is (eql 3 (first (third vports))))))
      (clautolisp.autolisp-runtime:set-runtime-session-dialect
       session (clautolisp.autolisp-reader:autolisp-dialect-strict)))))

(test command-mview-fit-covers-the-printable-area
  ;; deferred-cadgui-layouts-plotting item 4: MVIEW Fit creates one viewport covering the
  ;; current layout's PRINTABLE AREA -- the paper size (plot-settings 44/45) inset by the
  ;; unprintable margins (40 left / 41 bottom / 42 right / 43 top). With paper 200x100 and
  ;; margins L10 B5 R10 T5 the printable rect is (10,5)-(190,95): width 180, height 90,
  ;; centre (100,50).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "Plan"))
    (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "Plan"))
    ;; a known paper + margins on the layout's live plot settings
    (clautolisp.cador::%layout-set-plot-setting mock "Plan" 44 200d0)
    (clautolisp.cador::%layout-set-plot-setting mock "Plan" 45 100d0)
    (clautolisp.cador::%layout-set-plot-setting mock "Plan" 40 10d0)
    (clautolisp.cador::%layout-set-plot-setting mock "Plan" 41 5d0)
    (clautolisp.cador::%layout-set-plot-setting mock "Plan" 42 10d0)
    (clautolisp.cador::%layout-set-plot-setting mock "Plan" 43 5d0)
    (clautolisp.autolisp-host:host-command mock '("._mview" "_f"))
    (let ((members (clautolisp.drawing:block-entities
                    (clautolisp.cador::cador-active-drawing mock) "*Paper_Space0")))
      (is (= 1 (length members)))
      (let ((vp (first members)))
        (is (eq :viewport (clautolisp.drawing:entity-handle-kind vp)))
        (is (< (abs (- 180d0 (clautolisp.cador::%entity-group-value vp 40))) 1d-6))  ; width
        (is (< (abs (- 90d0 (clautolisp.cador::%entity-group-value vp 41))) 1d-6))   ; height
        (let ((c (clautolisp.cador::%entity-group-value vp 10)))
          (is (< (abs (- 100d0 (first c))) 1d-6))      ; centre x
          (is (< (abs (- 50d0 (second c))) 1d-6)))))))   ; centre y

(test command-mview-tiling-splits-the-region-per-vendor
  ;; MVIEW 2/3/4 tile a region into that many viewports. The piece geometry is COMMON to both
  ;; vendors; the numbering order diverges for 3 Left/Above/Below and for 4. Measured AutoCAD
  ;; 2022 (pfenny) + BricsCAD V26 (thalassa), 2026-12-23. AutoCAD 2022 is normative (strict).
  (labels ((mv (dialect &rest tokens)
             (let* ((mock (make-cador))
                    (drawing (clautolisp.cador::cador-active-drawing mock))
                    (session (clautolisp.autolisp-runtime:evaluation-context-session
                              (clautolisp.autolisp-runtime:current-evaluation-context))))
               (unwind-protect
                    (progn
                      (clautolisp.autolisp-runtime:set-runtime-session-dialect session dialect)
                      (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
                      (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
                      (clautolisp.autolisp-host:host-command mock (cons "._mview" tokens))
                      (mapcar (lambda (vp)
                                (let ((c (clautolisp.cador::%entity-group-value vp 10))
                                      (w (clautolisp.cador::%entity-group-value vp 40))
                                      (h (clautolisp.cador::%entity-group-value vp 41)))
                                  (list (clautolisp.cador::%entity-group-value vp 69)
                                        (- (first c) (/ w 2)) (- (second c) (/ h 2))
                                        (+ (first c) (/ w 2)) (+ (second c) (/ h 2)))))
                              (clautolisp.drawing:block-entities drawing "*Paper_Space0")))
                 (clautolisp.autolisp-runtime:set-runtime-session-dialect
                  session (clautolisp.autolisp-reader:autolisp-dialect-strict)))))
           (box (bs id) (cdr (assoc id bs)))
           (box= (b x0 y0 x1 y1)
             (and b (< (abs (- x0 (first b))) 1d-3) (< (abs (- y0 (second b))) 1d-3)
                  (< (abs (- x1 (third b))) 1d-3) (< (abs (- y1 (fourth b))) 1d-3))))
    (let ((ac (clautolisp.autolisp-reader:autolisp-dialect-strict))
          (bc (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad)))
      ;; MVIEW 2 (default Vertical): 3=left, 4=right.
      (let ((bs (mv ac "2" "0,0" "200,150")))
        (is (= 2 (length bs)))
        (is (box= (box bs 3) 0d0 0d0 100d0 150d0))
        (is (box= (box bs 4) 100d0 0d0 200d0 150d0)))
      ;; MVIEW 2 Horizontal: 3=bottom, 4=top.
      (let ((bs (mv ac "2" "_h" "0,0" "200,150")))
        (is (box= (box bs 3) 0d0 0d0 200d0 75d0))
        (is (box= (box bs 4) 0d0 75d0 200d0 150d0)))
      ;; MVIEW 3 (default Right): 3=top-left, 4=bottom-left, 5=right-full (both vendors).
      (let ((bs (mv ac "3" "0,0" "200,150")))
        (is (= 3 (length bs)))
        (is (box= (box bs 3) 0d0 75d0 100d0 150d0))
        (is (box= (box bs 4) 0d0 0d0 100d0 75d0))
        (is (box= (box bs 5) 100d0 0d0 200d0 150d0)))
      ;; MVIEW 3 Above DIVERGES: AutoCAD 3=BL,4=BR,5=top; BricsCAD 3=top,4=BL,5=BR.
      (let ((bs (mv ac "3" "_a" "0,0" "200,150")))
        (is (box= (box bs 3) 0d0 0d0 100d0 75d0))
        (is (box= (box bs 5) 0d0 75d0 200d0 150d0)))
      (let ((bs (mv bc "3" "_a" "0,0" "200,150")))
        (is (box= (box bs 3) 0d0 75d0 200d0 150d0))
        (is (box= (box bs 4) 0d0 0d0 100d0 75d0)))
      ;; MVIEW 4 DIVERGES in order: AutoCAD 3=TR,4=TL,5=BL,6=BR; BricsCAD 3=TL,4=TR,...
      (let ((bs (mv ac "4" "0,0" "200,150")))
        (is (= 4 (length bs)))
        (is (box= (box bs 3) 100d0 75d0 200d0 150d0))
        (is (box= (box bs 4) 0d0 75d0 100d0 150d0))
        (is (box= (box bs 5) 0d0 0d0 100d0 75d0))
        (is (box= (box bs 6) 100d0 0d0 200d0 75d0)))
      (let ((bs (mv bc "4" "0,0" "200,150")))
        (is (box= (box bs 3) 0d0 75d0 100d0 150d0))
        (is (box= (box bs 4) 100d0 75d0 200d0 150d0))))))

(test command-mview-on-off-and-lock-toggle-the-viewport-flags
  ;; MVIEW ON / OFF / Lock operate on selected viewports (measured identical on AutoCAD 2022
  ;; and BricsCAD V26, 2026-12-23): OFF sets the group-90 bit #x20000 and group 68 = 0, and
  ;; the viewport drops out of (vports); ON clears the bit (68 = 2 under the default AutoCAD
  ;; dialect) and re-lists it; Lock ON / OFF set / clear the group-90 lock bit #x4000. The
  ;; viewport is selected here by its ename (a paper-space viewport is not (entlast)).
  (labels ((vp-handle (mock)
             (let ((blk (clautolisp.cador::%current-paper-space-block mock)))
               (loop for h in (clautolisp.cador::%block-entity-handles mock blk)
                     for e = (clautolisp.cador::cador-find-entity-by-handle mock h)
                     when (and e (eq (clautolisp.cador::entity-handle-kind e) :viewport))
                       return h)))
           (ids (mock) (mapcar #'first (clautolisp.autolisp-host:host-viewports mock)))
           (g90 (vp) (clautolisp.cador::%entity-group-value vp 90))
           (g68 (vp) (clautolisp.cador::%entity-group-value vp 68)))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
      (clautolisp.autolisp-host:host-command mock '("._mview" "0,0" "200,150"))
      ;; Select the viewport by its ename (a paper-space viewport is not (entlast)).
      (let* ((vh (vp-handle mock))
             (vp (clautolisp.cador::cador-find-entity-by-handle mock vh))
             (en (clautolisp.cador::handle->ename mock vh)))
        (is (not (null vp)))
        (is (not (null (member 3 (ids mock)))))                 ; listed while on
        ;; OFF
        (clautolisp.autolisp-host:host-command mock (list "._mview" "_off" en ""))
        (is (logtest (g90 vp) #x20000))
        (is (eql 0 (g68 vp)))
        (is (null (member 3 (ids mock))))                       ; dropped from (vports)
        ;; ON
        (clautolisp.autolisp-host:host-command mock (list "._mview" "_on" en ""))
        (is (not (logtest (g90 vp) #x20000)))
        (is (eql 2 (g68 vp)))                                   ; AutoCAD active = 2
        (is (not (null (member 3 (ids mock)))))                 ; re-listed
        ;; Lock ON then OFF
        (clautolisp.autolisp-host:host-command mock (list "._mview" "_l" "_on" en ""))
        (is (logtest (g90 vp) #x4000))
        (clautolisp.autolisp-host:host-command mock (list "._mview" "_l" "_off" en ""))
        (is (not (logtest (g90 vp) #x4000)))))))

(test command-mview-object-makes-a-non-rectangular-viewport
  ;; deferred-cadgui-layouts-plotting item 4: MVIEW Object converts a closed paper-space
  ;; object into a NON-RECTANGULAR floating viewport clipped to it. Measured on BricsCAD V26
  ;; (thalassa) + AutoCAD 2022 (pfenny), 2026-12-25: MVIEW Object on a circle r3 at (14,8)
  ;; gives a viewport 10=(14,8) 40=41=6 (centre +/- radius = the circle's bounding box), the
  ;; standard DXF non-rectangular-clip bit #x10000 set in group 90, group 340 -> the circle,
  ;; and the circle kept. The non-rect divergence: AutoCAD CLEARS the UCS-icon bit #x20
  ;; (rect 819296 -> 884800), BricsCAD KEEPS it (819296 -> 884832). Both base off the common
  ;; grid-off flag 819296, so the non-rect flag is deterministic and asserted exactly.
  (labels ((paper-of (mock kind)
             (let ((blk (clautolisp.cador::%current-paper-space-block mock)))
               (loop for h in (clautolisp.cador::%block-entity-handles mock blk)
                     for e = (clautolisp.cador::cador-find-entity-by-handle mock h)
                     when (and e (eq (clautolisp.cador::entity-handle-kind e) kind))
                       return (values h e))))
           (g (vp code) (clautolisp.cador::%entity-group-value vp code))
           (build (mock)
             (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
             (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
             (clautolisp.autolisp-host:host-command mock '("._pspace"))
             (clautolisp.autolisp-host:host-command mock '("._circle" "14,8" "3"))
             (multiple-value-bind (ch ce) (paper-of mock :circle)
               (declare (ignore ce))
               (clautolisp.autolisp-host:host-command
                mock (list "._mview" "_object" (clautolisp.cador::handle->ename mock ch)))
               ch)))
    ;; Default (strict -> AutoCAD normative): clip bit set, UCS-icon bit #x20 cleared.
    (let ((mock (make-cador)))
      (let ((ch (build mock)))
        (multiple-value-bind (vh vp) (paper-of mock :viewport)
          (declare (ignore vh))
          (is (not (null vp)))
          (is (logtest (g vp 90) #x10000))          ; non-rectangular clip bit set
          (is (not (logtest (g vp 90) #x20)))       ; AutoCAD clears the UCS-icon bit
          (is (eql 884800 (g vp 90)))               ; 819296 | #x10000 & ~#x20 (AutoCAD measured)
          (is (equal ch (g vp 340)))                ; 340 hard-pointer -> the boundary
          (let ((c (g vp 10)))                      ; viewport spans the circle's bbox
            (is (< (abs (- 14.0d0 (first c))) 1d-6))
            (is (< (abs (- 8.0d0 (second c))) 1d-6)))
          (is (< (abs (- 6.0d0 (g vp 40))) 1d-6))   ; width  = diameter
          (is (< (abs (- 6.0d0 (g vp 41))) 1d-6))   ; height = diameter
          (is (not (null (clautolisp.cador::cador-find-entity-by-handle mock ch)))))))  ; kept
    ;; Under a BricsCAD dialect: #x10000 set, #x20 kept, exact flag 884832 (directly measured).
    (let* ((mock (make-cador))
           (session (clautolisp.autolisp-runtime:evaluation-context-session
                     (clautolisp.autolisp-runtime:current-evaluation-context))))
      (unwind-protect
           (progn
             (clautolisp.autolisp-runtime:set-runtime-session-dialect
              session (clautolisp.autolisp-reader:find-autolisp-dialect :bricscad))
             (build mock)
             (multiple-value-bind (vh vp) (paper-of mock :viewport)
               (declare (ignore vh))
               (is (logtest (g vp 90) #x10000))
               (is (logtest (g vp 90) #x20))        ; BricsCAD keeps the UCS-icon bit
               (is (eql 884832 (g vp 90)))))        ; 819296 | #x10000 (BricsCAD V26 measured)
        (clautolisp.autolisp-runtime:set-runtime-session-dialect
         session (clautolisp.autolisp-reader:autolisp-dialect-strict))))))

(test command-mview-polygonal-makes-a-closed-boundary-viewport
  ;; deferred-cadgui-layouts-plotting item 4: MVIEW Polygonal builds a closed LWPOLYLINE
  ;; boundary through the picked points and clips a viewport to it. Measured on AutoCAD 2022
  ;; (pfenny, 2026-12-25): the boundary is a closed LWPOLYLINE (group 70 bit 1) on the current
  ;; layer with the picked vertices, and the viewport (group 90 clip bit #x10000) hard-points
  ;; it through 340, spanning its bounding box -- points (20,2)(26,2)(26,8)(23,11)(20,8) give
  ;; 10=(23,6.5) 40=6 41=9.
  (labels ((paper-of (mock kind)
             (let ((blk (clautolisp.cador::%current-paper-space-block mock)))
               (loop for h in (clautolisp.cador::%block-entity-handles mock blk)
                     for e = (clautolisp.cador::cador-find-entity-by-handle mock h)
                     when (and e (eq (clautolisp.cador::entity-handle-kind e) kind))
                       return (values h e))))
           (g (vp code) (clautolisp.cador::%entity-group-value vp code)))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
      (clautolisp.autolisp-host:host-command mock '("._pspace"))
      (clautolisp.autolisp-host:host-command
       mock '("._mview" "_polygonal" "20,2" "26,2" "26,8" "23,11" "20,8" "_close"))
      (multiple-value-bind (bh boundary) (paper-of mock :lwpolyline)
        (is (not (null boundary)))                        ; a closed LWPOLYLINE boundary exists
        (is (logtest (g boundary 70) 1))                  ; closed
        (multiple-value-bind (vh vp) (paper-of mock :viewport)
          (declare (ignore vh))
          (is (not (null vp)))
          (is (logtest (g vp 90) #x10000))                ; non-rectangular clip bit
          (is (equal bh (g vp 340)))                      ; 340 -> the polyline boundary
          (let ((c (g vp 10)))                            ; viewport spans the polygon bbox
            (is (< (abs (- 23.0d0 (first c))) 1d-6))
            (is (< (abs (- 6.5d0 (second c))) 1d-6)))
          (is (< (abs (- 6.0d0 (g vp 40))) 1d-6))         ; width  = 26-20
          (is (< (abs (- 9.0d0 (g vp 41))) 1d-6)))))))    ; height = 11-2

(test command-mview-shadeplot-sets-the-viewport-shade-plot-mode
  ;; deferred-cadgui-layouts-plotting item 4: MVIEW Shadeplot <mode> <selection> sets the
  ;; selected viewports' shade-plot mode in group 170 (the ACSHADEPLOT enum: As-displayed 0,
  ;; Wireframe 1, Hidden 2, Rendered 3). Group 170 = ShadePlot mode is the standard
  ;; AcDbViewport DXF code: measured on AutoCAD 2022 (pfenny, 2026-12-25 -- MVIEW Shadeplot
  ;; Hidden set 170 = 2) and carried by BricsCAD V26 (thalassa, 2026-12-25 -- a fresh viewport
  ;; reports (170 . 0)). A fresh cador viewport likewise carries (170 . 0).
  (labels ((paper-of (mock kind)
             (let ((blk (clautolisp.cador::%current-paper-space-block mock)))
               (loop for h in (clautolisp.cador::%block-entity-handles mock blk)
                     for e = (clautolisp.cador::cador-find-entity-by-handle mock h)
                     when (and e (eq (clautolisp.cador::entity-handle-kind e) kind))
                       return (values h e))))
           (g (vp code) (clautolisp.cador::%entity-group-value vp code)))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
      (clautolisp.autolisp-host:host-command mock '("._pspace"))
      (clautolisp.autolisp-host:host-command mock '("._mview" "4,4" "16,11"))
      (multiple-value-bind (vh vp) (paper-of mock :viewport)
        (is (not (null vp)))
        (is (eql 0 (g vp 170)))                      ; fresh viewport = As-displayed
        (clautolisp.autolisp-host:host-command
         mock (list "._mview" "_shadeplot" "_hidden" (clautolisp.cador::handle->ename mock vh) ""))
        (is (eql 2 (g vp 170)))                      ; Hidden
        (clautolisp.autolisp-host:host-command
         mock (list "._mview" "_shadeplot" "_wireframe" (clautolisp.cador::handle->ename mock vh) ""))
        (is (eql 1 (g vp 170)))                      ; Wireframe
        (clautolisp.autolisp-host:host-command
         mock (list "._mview" "_shadeplot" "_as" (clautolisp.cador::handle->ename mock vh) ""))
        (is (eql 0 (g vp 170)))                      ; back to As-displayed
        (clautolisp.autolisp-host:host-command
         mock (list "._mview" "_shadeplot" "_rendered" (clautolisp.cador::handle->ename mock vh) ""))
        (is (eql 3 (g vp 170)))))))                  ; Rendered

(test command-mview-restore-recreates-a-saved-vports-config-as-floating-viewports
  ;; deferred-cadgui-layouts-plotting item 4: MVIEW Restore <config> <corner1> <corner2>
  ;; recreates a saved VPORTS configuration (from -VPORTS Save) as floating viewports, each
  ;; saved tile's normalised [0,1] rectangle scaled into the region. The saved-config model
  ;; and the floating-viewport primitive are both measured (viewports.lisp /
  ;; %mview-create-viewport); this exercises the region mapping.
  (labels ((vps (mock)                              ; (cx cy w h) per paper-space viewport entity
             (let ((blk (clautolisp.cador::%current-paper-space-block mock)))
               (loop for h in (clautolisp.cador::%block-entity-handles mock blk)
                     for e = (clautolisp.cador::cador-find-entity-by-handle mock h)
                     when (and e (eq (clautolisp.cador::entity-handle-kind e) :viewport))
                       collect (let ((c (clautolisp.cador::%entity-group-value e 10)))
                                 (list (first c) (second c)
                                       (clautolisp.cador::%entity-group-value e 40)
                                       (clautolisp.cador::%entity-group-value e 41)))))))
    ;; (a) single-tile config: deterministic region mapping. The default model config is one
    ;; viewport over the normalised [0,1] square, so Restore into (2,2)-(18,12) gives one
    ;; floating viewport centred (10,7), 16 x 10.
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._-vports" "_S" "CFG1"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
      (clautolisp.autolisp-host:host-command mock '("._pspace"))
      (clautolisp.autolisp-host:host-command mock '("._mview" "_restore" "CFG1" "2,2" "18,12"))
      (let ((v (vps mock)))
        (is (= 1 (length v)))
        (destructuring-bind (cx cy w h) (first v)
          (is (< (abs (- 10.0d0 cx)) 1d-6))
          (is (< (abs (- 7.0d0 cy)) 1d-6))
          (is (< (abs (- 16.0d0 w)) 1d-6))
          (is (< (abs (- 10.0d0 h)) 1d-6)))))
    ;; (b) two-tile config (a -VPORTS 2 Vertical split): two floating viewports whose union
    ;; fills the region (0,0)-(20,10), whatever the per-vendor split orientation.
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-command mock '("._-vports" "2" "_V"))
      (clautolisp.autolisp-host:host-command mock '("._-vports" "_S" "CFG2"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_n" "P"))
      (clautolisp.autolisp-host:host-command mock '("._-layout" "_s" "P"))
      (clautolisp.autolisp-host:host-command mock '("._pspace"))
      (clautolisp.autolisp-host:host-command mock '("._mview" "_restore" "CFG2" "0,0" "20,10"))
      (let ((v (vps mock)))
        (is (= 2 (length v)))
        (let ((minx (reduce #'min v :key (lambda (r) (- (first r) (/ (third r) 2.0d0)))))
              (maxx (reduce #'max v :key (lambda (r) (+ (first r) (/ (third r) 2.0d0)))))
              (miny (reduce #'min v :key (lambda (r) (- (second r) (/ (fourth r) 2.0d0)))))
              (maxy (reduce #'max v :key (lambda (r) (+ (second r) (/ (fourth r) 2.0d0))))))
          (is (< (abs (- 0.0d0 minx)) 1d-6))
          (is (< (abs (- 20.0d0 maxx)) 1d-6))
          (is (< (abs (- 0.0d0 miny)) 1d-6))
          (is (< (abs (- 10.0d0 maxy)) 1d-6)))))))

;;; --- per-style overrides: DIMOVERRIDE --------------------------------------

(test command-dimoverride-applies-reads-back-and-clears
  ;; DIMOVERRIDE writes per-dimension style overrides as ACAD DSTYLE XData; they read
  ;; back by var name and round-trip through (entget <dim> '("ACAD")); Clear removes them.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
    (let ((dim (host-entlast mock))
          (e (first (clautolisp.cador::%all-dimensions mock))))
      (is (not (null e)))
      (is (null (clautolisp.cador::%dimension-overrides mock e)))
      ;; DIMTXT (real code 140) = 0.5, DIMCLRD (int code 176) = 1
      (clautolisp.autolisp-host:host-command
       mock (list "._dimoverride" "DIMTXT" "0.5" "DIMCLRD" "1" "" dim ""))
      (let ((ov (clautolisp.cador::%dimension-overrides mock e)))
        (is (= 2 (length ov)))
        (let ((txt (assoc "DIMTXT" ov :test #'string-equal))
              (clr (assoc "DIMCLRD" ov :test #'string-equal)))
          (is (and txt (< (abs (- (cdr txt) 0.5d0)) 1d-6)))
          (is (and clr (eql (cdr clr) 1)))))
      ;; (entget) with the ACAD app shows the XData cell
      (let ((xd (cdr (assoc -3 (clautolisp.autolisp-host:host-entget
                                mock dim (list "ACAD"))))))
        (is (not (null xd))))
      ;; Clear
      (clautolisp.autolisp-host:host-command mock (list "._dimoverride" "_Clear" dim ""))
      (is (null (clautolisp.cador::%dimension-overrides mock e))))))

(test dimension-draw-captures-overrides-vs-its-saved-style
  ;; Automatic draw-time capture: Save the current vars into MY, change DIMTXT, then
  ;; draw a dimension -- the new dimension records DIMTXT as an override (it differs
  ;; from the value stored in MY). An unchanged var (DIMCLRD) is NOT captured.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimstyle" "_Save" "MY"))
    (clautolisp.cador::cador-set-sysvar mock "DIMTXT" 0.75d0)
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let ((e (first (clautolisp.cador::%all-dimensions mock))))
      (is (not (null e)))
      (when e
        (let ((ov (clautolisp.cador::%dimension-overrides mock e)))
          (let ((txt (assoc "DIMTXT" ov :test #'string-equal)))
            (is (and txt (< (abs (- (cdr txt) 0.75d0)) 1d-6))))
          (is (null (assoc "DIMCLRD" ov :test #'string-equal))))))))

(test dimension-draw-with-an-unsaved-style-captures-no-overrides
  ;; The default Standard style is never Saved (its record stores only the structural
  ;; code 70, no DIM* values), so a dimension drawn after changing a var records NO
  ;; automatic override -- existing dimensions are unaffected by the capture.
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-set-sysvar mock "DIMTXT" 0.75d0)
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (let ((e (first (clautolisp.cador::%all-dimensions mock))))
      (is (not (null e)))
      (when e
        (is (null (clautolisp.cador::%dimension-overrides mock e)))))))

(test command-dimoverride-string-var-round-trips
  ;; DIMPOST (text var, code 3) round-trips as a string override.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "5"))
    (clautolisp.autolisp-host:host-command mock '("._dimradius" "5,0" "10,0"))
    (let ((dim (host-entlast mock))
          (e (first (clautolisp.cador::%all-dimensions mock))))
      (clautolisp.autolisp-host:host-command
       mock (list "._dimoverride" "DIMPOST" "mm" "" dim ""))
      (let ((post (assoc "DIMPOST" (clautolisp.cador::%dimension-overrides mock e)
                         :test #'string-equal)))
        (is (and post (stringp (cdr post)) (string= "mm" (cdr post))))))))

;;; --- RENAME / PURGE for blocks and table-only kinds (UCS / View) ------------

(test command-rename-block-follows-inserts-and-geometry
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "OLD"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.autolisp-host:host-command mock '("._insert" "OLD" "0,0" "1" "1" "0"))
    (clautolisp.autolisp-host:host-command mock '("._rename" "_Block" "OLD" "SHINY"))
    (let ((drawing (clautolisp.cador::cador-active-drawing mock)))
      (is (not (null (clautolisp.drawing:find-block drawing "SHINY"))))
      (is (null (clautolisp.drawing:find-block drawing "OLD")))
      (is (not (null (clautolisp.cador::cador-find-table-record mock :block-record "SHINY"))))
      (is (= 1 (length (clautolisp.cador::%block-member-entities mock "SHINY"))))
      (is (null (clautolisp.cador::%block-member-entities mock "OLD")))
      (let ((ins (find-if (lambda (e) (eq (clautolisp.drawing:entity-handle-kind e) :insert))
                          (clautolisp.cador::%selectable-entities mock))))
        (is (string-equal "SHINY" (clautolisp.cador::%entity-group-value ins 2)))))))

(test command-rename-block-refuses-a-layout-space-block
  (let ((mock (make-cador)))
    ;; renaming *Model_Space is refused (returns NIL, nothing changes)
    (is (null (clautolisp.cador::%rename-block mock "*Model_Space" "MS")))))

(test command-purge-block-drops-unreferenced-keeps-referenced
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "USED"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.autolisp-host:host-command mock '("._bedit" "UNUSED"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "2"))
    (clautolisp.autolisp-host:host-command mock '("._bclose"))
    (clautolisp.autolisp-host:host-command mock '("._insert" "USED" "0,0" "1" "1" "0"))
    (clautolisp.autolisp-host:host-command mock '("._purge" "_Block"))
    (let ((drawing (clautolisp.cador::cador-active-drawing mock)))
      (is (not (null (clautolisp.drawing:find-block drawing "USED"))))
      (is (null (clautolisp.drawing:find-block drawing "UNUSED")))
      (is (null (clautolisp.cador::cador-find-table-record mock :block-record "UNUSED")))
      (is (null (clautolisp.cador::%block-member-entities mock "UNUSED"))))))

(test command-rename-ucs-rekeys-and-follows-ucsname
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.cador::make-symbol-table-record
           :kind :ucs :name "WORK" :data (list (cons 0 "UCS") (cons 2 "WORK"))))
    (clautolisp.autolisp-host:host-command mock '("._rename" "_Ucs" "WORK" "SITE"))
    (is (not (null (clautolisp.cador::cador-find-table-record mock :ucs "SITE"))))
    (is (null (clautolisp.cador::cador-find-table-record mock :ucs "WORK")))))

(test command-purge-view-drops-saved-views
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.cador::make-symbol-table-record
           :kind :view :name "TOP" :data (list (cons 0 "VIEW") (cons 2 "TOP"))))
    (clautolisp.autolisp-host:host-command mock '("._purge" "_View"))
    (is (null (clautolisp.cador::cador-find-table-record mock :view "TOP")))))

(test command-rename-viewport-rekeys-config-and-protects-active
  ;; A saved viewport configuration lives in both the :vport table and the
  ;; configuration store; RENAME Viewport re-keys both. The live *Active
  ;; configuration is never renamed.
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.cador::make-symbol-table-record
           :kind :vport :name "TWO" :data (list (cons 0 "VPORT") (cons 2 "TWO"))))
    (setf (gethash "TWO" (clautolisp.cador::%cador-viewport-configurations mock))
          '(dummy))
    (clautolisp.autolisp-host:host-command mock '("._rename" "_Viewport" "TWO" "SPLIT"))
    (is (not (null (clautolisp.cador::cador-find-table-record mock :vport "SPLIT"))))
    (is (null (clautolisp.cador::cador-find-table-record mock :vport "TWO")))
    (is (not (null (gethash "SPLIT"
                            (clautolisp.cador::%cador-viewport-configurations mock)))))
    (is (null (gethash "TWO"
                       (clautolisp.cador::%cador-viewport-configurations mock))))
    ;; *Active is the live configuration, not a saved one: refuse to rename it.
    (clautolisp.autolisp-host:host-command mock '("._rename" "_Viewport" "*Active" "NOPE"))
    (is (not (null (clautolisp.cador::cador-find-table-record mock :vport "*Active"))))
    (is (null (clautolisp.cador::cador-find-table-record mock :vport "NOPE")))))

(test command-purge-viewport-drops-saved-keeps-active
  ;; PURGE Viewport drops every saved configuration (from both stores) but keeps
  ;; the live *Active record.
  (let ((mock (make-cador)))
    (clautolisp.cador::cador-add-table-record
     mock (clautolisp.cador::make-symbol-table-record
           :kind :vport :name "TWO" :data (list (cons 0 "VPORT") (cons 2 "TWO"))))
    (setf (gethash "TWO" (clautolisp.cador::%cador-viewport-configurations mock))
          '(dummy))
    (clautolisp.autolisp-host:host-command mock '("._purge" "_Viewport"))
    (is (null (clautolisp.cador::cador-find-table-record mock :vport "TWO")))
    (is (null (gethash "TWO"
                       (clautolisp.cador::%cador-viewport-configurations mock))))
    (is (not (null (clautolisp.cador::cador-find-table-record mock :vport "*Active"))))))

;;; --- CIRCLE tangent: curved cases (Apollonius + arc sweeps) ----------------

(defun %ct-tangent-to-circle-p (center r cx cy cr)
  "True iff a circle (CENTER, R) is tangent (externally or internally) to circle
(CX CY CR)."
  (let ((d (sqrt (+ (expt (- (first center) cx) 2) (expt (- (second center) cy) 2)))))
    (or (< (abs (- d (+ r cr))) 1d-4)
        (< (abs (- d (abs (- r cr)))) 1d-4))))

(test circle-ttt-three-circles-apollonius
  ;; Three unit circles; the chosen solution is tangent to all three (CCC).
  (let* ((t1 (list :circle 0d0 0d0 1d0 0d0 0d0))
         (t2 (list :circle 5d0 0d0 1d0 5d0 0d0))
         (t3 (list :circle 2.5d0 4d0 1d0 2.5d0 4d0))
         (sol (clautolisp.cador::circle-ttt t1 t2 t3)))
    (is (not (null sol)))
    (when sol
      (let ((c (car sol)) (r (cdr sol)))
        (is (%ct-tangent-to-circle-p c r 0d0 0d0 1d0))
        (is (%ct-tangent-to-circle-p c r 5d0 0d0 1d0))
        (is (%ct-tangent-to-circle-p c r 2.5d0 4d0 1d0))))))

(test circle-ttt-two-lines-and-a-circle
  ;; x-axis + y-axis + a circle: the solution is tangent to both axes and the circle.
  (let* ((t1 (list :line 0d0 0d0 10d0 0d0 5d0 -1d0))
         (t2 (list :line 0d0 0d0 0d0 10d0 -1d0 5d0))
         (t3 (list :circle 6d0 6d0 1d0 6d0 6d0))
         (sol (clautolisp.cador::circle-ttt t1 t2 t3)))
    (is (not (null sol)))
    (when sol
      (let* ((c (car sol)) (r (cdr sol)) (cx (first c)) (cy (second c)))
        (is (< (abs (- (abs cy) r)) 1d-4))      ; tangent to x-axis
        (is (< (abs (- (abs cx) r)) 1d-4))      ; tangent to y-axis
        (is (%ct-tangent-to-circle-p c r 6d0 6d0 1d0))))))

(test circle-ttr-arc-respects-the-sweep
  ;; x-axis + an arc centred (0,3) r 2. A radius-0.5 circle sits at (0,0.5) touching
  ;; the x-axis and the arc's BOTTOM (angle 3pi/2). A sweep including the bottom
  ;; yields that solution; a top-only sweep excludes the touch -> no solution.
  (let ((line (list :line -10d0 0d0 10d0 0d0 0d0 1d0)))
    (let ((sol (clautolisp.cador::circle-ttr
                line (list :arc 0d0 3d0 2d0 pi (* 1.99d0 pi) 0d0 1d0) 0.5d0)))
      (is (not (null sol)))
      (when sol
        (is (< (abs (- (second sol) 0.5d0)) 1d-4))))   ; centre y = r = 0.5
    (let ((sol2 (clautolisp.cador::circle-ttr
                 line (list :arc 0d0 3d0 2d0 0d0 pi 0d0 5d0) 0.5d0)))
      (is (null sol2)))))                               ; bottom touch off the top sweep

(test tangent-target-polyline-straight-span-reduces-to-a-line
  ;; %tangent-target on an LWPOLYLINE reduces the span nearest the pick: a straight span
  ;; becomes a FINITE :LINE target (an 8th element marks it finite, so the tangent contact
  ;; is clipped to the segment -- unlike a standalone LINE's infinite line).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._pline" "0,0" "10,0" ""))
    (let* ((e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value
                     (host-entlast mock))))
           (target (clautolisp.cador::%tangent-target mock e '(5.0d0 0.1d0))))
      (is (eq :line (first target)))
      (is (< (abs (- (nth 1 target) 0.0d0)) 1d-9))     ; span start (0,0)
      (is (< (abs (- (nth 2 target) 0.0d0)) 1d-9))
      (is (< (abs (- (nth 3 target) 10.0d0)) 1d-9))    ; span end (10,0)
      (is (< (abs (- (nth 4 target) 0.0d0)) 1d-9))
      (is (not (null (nth 7 target)))))))               ; marked finite (clips to the span)

(test circle-ttr-polyline-span-clips-the-tangent-to-the-finite-segment
  ;; A straight polyline span is a FINITE line: a tangent circle whose contact point
  ;; falls on the span's EXTENSION is rejected (the standalone infinite line accepts it).
  ;; Span / line (0,0)-(10,0); a target circle at (30,5) r2; radius-3 tangent circles sit
  ;; at centre y=3 with foot x ~ 25.4 / 34.6 -- both OUTSIDE [0,10].
  (let ((infinite (list :line 0d0 0d0 10d0 0d0 5d0 0d0))          ; standalone LINE: infinite
        (finite   (list :line 0d0 0d0 10d0 0d0 5d0 0d0 t))        ; polyline span: finite
        (circ     (list :circle 30d0 5d0 2d0 30d0 5d0)))
    ;; the infinite line admits a solution (foot on the line's extension is fine)
    (is (not (null (clautolisp.cador::circle-ttr infinite circ 3d0))))
    ;; the finite span clips it away -> no in-span tangent
    (is (null (clautolisp.cador::circle-ttr finite circ 3d0))))
  ;; and when the contact DOES fall within the span, the finite target keeps the solution:
  ;; target circle at (5,8) r2 -> the radius-3 tangent circle sits at (5,3), foot (5,0).
  (let ((finite (list :line 0d0 0d0 10d0 0d0 5d0 0d0 t))
        (circ   (list :circle 5d0 8d0 2d0 5d0 8d0)))
    (let ((sol (clautolisp.cador::circle-ttr finite circ 3d0)))
      (is (not (null sol)))
      (when sol
        (is (< (abs (- (first sol) 5d0)) 1d-4))          ; centre x = 5 (foot in [0,10])
        (is (< (abs (- (second sol) 3d0)) 1d-4))))))      ; centre y = r = 3

(test tangent-target-polyline-bulged-span-reduces-to-an-arc
  ;; A bulged LWPOLYLINE span becomes an :ARC target: a quarter-circle span (1,0)->(0,1)
  ;; with bulge tan(pi/8) is the CCW arc of radius 1 about the origin, sweep 0 -> pi/2.
  (let ((mock (make-cador)))
    (clautolisp.cador::%command-entity
     mock (list (cons 0 "LWPOLYLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                (cons 8 "0") (cons 90 2) (cons 70 0)
                (cons 10 (list 1.0d0 0.0d0)) (cons 42 (tan (/ pi 8)))
                (cons 10 (list 0.0d0 1.0d0))))
    (let* ((e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value
                     (host-entlast mock))))
           ;; pick on the arc at 45 degrees
           (target (clautolisp.cador::%tangent-target
                    mock e (list (cos (/ pi 4)) (sin (/ pi 4))))))
      (is (eq :arc (first target)))
      (is (< (abs (- (nth 1 target) 0.0d0)) 1d-6))      ; centre (0,0)
      (is (< (abs (- (nth 2 target) 0.0d0)) 1d-6))
      (is (< (abs (- (nth 3 target) 1.0d0)) 1d-6))      ; radius 1
      (is (< (abs (- (nth 4 target) 0.0d0)) 1d-6))      ; start angle 0
      (is (< (abs (- (nth 5 target) (/ pi 2))) 1d-6))))) ; end angle pi/2

(defun %ct-old-polyline (mock verts &optional (closed 0))
  "Build a 2D old-style (VERTEX-run) POLYLINE in MOCK from VERTS -- a list of
(X Y BULGE) -- and return the POLYLINE entity (host-entlast skips the VERTEX /
SEQEND subentities)."
  (clautolisp.cador::%command-entity
   mock (list (cons 0 "POLYLINE") (cons 8 "0") (cons 66 1)
              (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 closed)))
  (dolist (v verts)
    (clautolisp.cador::%command-entity
     mock (list (cons 0 "VERTEX") (cons 8 "0")
                (cons 10 (list (float (first v) 1d0) (float (second v) 1d0) 0.0d0))
                (cons 42 (float (third v) 1d0)) (cons 70 0))))
  (clautolisp.cador::%command-entity mock (list (cons 0 "SEQEND") (cons 8 "0")))
  (clautolisp.cador::cador-find-entity-by-handle
   mock (clautolisp.autolisp-runtime:autolisp-ename-value (host-entlast mock))))

(test tangent-target-old-polyline-bulged-span-reduces-to-an-arc
  ;; An old-style (VERTEX-run) POLYLINE whose span (1,0)->(0,1) carries bulge tan(pi/8)
  ;; reduces to the CCW arc r1 about the origin, 0 -> pi/2 -- the VERTEX run is walked
  ;; through the host (the LWPOLYLINE path reads the groups inline; this one does not).
  (let* ((mock (make-cador))
         (e (%ct-old-polyline mock (list (list 1 0 (tan (/ pi 8))) (list 0 1 0))))
         (target (clautolisp.cador::%tangent-target
                  mock e (list (cos (/ pi 4)) (sin (/ pi 4))))))
    (is (eq :arc (first target)))
    (is (< (abs (- (nth 1 target) 0.0d0)) 1d-6))      ; centre (0,0)
    (is (< (abs (- (nth 2 target) 0.0d0)) 1d-6))
    (is (< (abs (- (nth 3 target) 1.0d0)) 1d-6))      ; radius 1
    (is (< (abs (- (nth 4 target) 0.0d0)) 1d-6))      ; start angle 0
    (is (< (abs (- (nth 5 target) (/ pi 2))) 1d-6)))) ; end angle pi/2

(test command-circle-ttr-tangent-to-an-old-style-polyline-span
  ;; End to end: a radius-2 circle tangent to an old-style POLYLINE's straight span (on
  ;; the x-axis) and a line (the y-axis) sits at (2,2), the quadrant nearest the picks.
  (let ((mock (make-cador)))
    (%ct-old-polyline mock (list (list 0 0 0) (list 10 0 0)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "5,0" "0,5" "2"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))
        (is (< (abs (- 2.0d0 (second c))) 1d-6)))
      (is (< (abs (- 2.0d0 (%ct-group data 40))) 1d-6)))))

(test command-circle-ttr-tangent-to-a-polyline-span
  ;; End to end: a radius-2 circle tangent to an LWPOLYLINE's straight span (on the x-axis)
  ;; and a line (the y-axis) sits at (2,2), the quadrant nearest the pick points.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._pline" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,10" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "5,0" "0,5" "2"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (- 2.0d0 (first c))) 1d-6))
        (is (< (abs (- 2.0d0 (second c))) 1d-6)))
      (is (< (abs (- 2.0d0 (%ct-group data 40))) 1d-6)))))

;;; --- ellipse tangents (deferred-cadgui-circle-tangent-curved) ----------------

(defun %ct-ellipse-point (ex ey mjx mjy mnx mny th)
  (list (+ ex (* mjx (cos th)) (* mnx (sin th)))
        (+ ey (* mjy (cos th)) (* mny (sin th)))))

(defun %ct-tangent-to-ellipse-p (center r ex ey mjx mjy mnx mny)
  "True iff a circle (CENTER, R) is tangent to the full ellipse (centre (EX EY),
major vector (MJX MJY), minor vector (MNX MNY)): the minimum distance from CENTER
to the ellipse equals R (dense sampling)."
  (let ((best nil) (n 4000))
    (dotimes (i n)
      (let* ((th (* 2d0 pi (/ i (float n 1d0))))
             (p (%ct-ellipse-point ex ey mjx mjy mnx mny th))
             (d (sqrt (+ (expt (- (first p) (first center)) 2)
                         (expt (- (second p) (second center)) 2)))))
        (when (or (null best) (< d best)) (setf best d))))
    (< (abs (- best r)) 1d-3)))

(test circle-ttr-ellipse-and-line-is-tangent-to-both
  ;; Ellipse centre (0,0), major (20,0), minor (0,10) [ratio 0.5], full. Its top is
  ;; (0,10) with a vertical normal; a radius-5 circle tangent there from outside is
  ;; centred (0,15), which is also tangent to the line y=20. Picks near the top choose it.
  (let* ((ell (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 10d0))
         (line (list :line -10d0 20d0 10d0 20d0 0d0 20d0))
         (c (clautolisp.cador::circle-ttr ell line 5d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (first c)) 1d-3))
      (is (< (abs (- (second c) 15d0)) 1d-3))
      (is (%ct-tangent-to-ellipse-p c 5d0 0d0 0d0 20d0 0d0 0d0 10d0))
      (is (< (abs (- (abs (- (second c) 20d0)) 5d0)) 1d-3)))))  ; dist to line y=20 = 5

(test circle-ttr-ellipse-and-circle-is-tangent-to-both
  ;; Same ellipse; a radius-5 circle tangent at the top (0,15) is externally tangent
  ;; to the circle centred (0,25) r5 (centres 10 apart = 5+5).
  (let* ((ell (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 10d0))
         (circ (list :circle 0d0 25d0 5d0 0d0 25d0))
         (c (clautolisp.cador::circle-ttr ell circ 5d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (first c)) 1d-3))
      (is (< (abs (- (second c) 15d0)) 1d-3))
      (is (%ct-tangent-to-ellipse-p c 5d0 0d0 0d0 20d0 0d0 0d0 10d0))
      (is (%ct-tangent-to-circle-p c 5d0 0d0 25d0 5d0)))))

(test circle-ttr-ellipse-sweep-rejects-an-off-sweep-touch
  ;; A half ellipse drawn over the TOP (params 0..pi: the +y half). The top solution
  ;; (0,15) touches at param pi/2, on the drawn sweep -> found. The same ellipse drawn
  ;; only over the BOTTOM half (params pi..2pi) has no on-sweep touch for a circle
  ;; tangent to the line y=20 above -> NIL.
  (let ((line (list :line -10d0 20d0 10d0 20d0 0d0 20d0)))
    (let ((c (clautolisp.cador::circle-ttr
              (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 pi 0d0 10d0) line 5d0)))
      (is (not (null c)))
      (when c (is (< (abs (- (second c) 15d0)) 1d-3))))
    (let ((c2 (clautolisp.cador::circle-ttr
               (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 pi pi 0d0 -10d0) line 5d0)))
      (is (null c2)))))

(test circle-ttt-one-ellipse-and-two-circles
  ;; Ellipse-in-Ttt, solved numerically. A ratio-1 ellipse (a circle) r2 at (0,3) and
  ;; two circles r3 at (4,0) and (-4,0); the radius-1 circle externally tangent to all
  ;; three is centred (0,0) -- distance to the ellipse 3 = 1+2, to each circle 4 = 1+3.
  ;; The radii differ so no internal-tangency solution shares the centre; picks near the
  ;; touch points (0,1) / (1,0) / (-1,0) choose it.  A ratio-1 ellipse keeps the answer
  ;; analytic while still exercising the ellipse-parameter solver path.
  (let* ((te (list :ellipse 0d0 3d0 2d0 0d0 0d0 2d0 0d0 (* 2d0 pi) 0d0 1d0))
         (c2 (list :circle 4d0 0d0 3d0 1d0 0d0))
         (c3 (list :circle -4d0 0d0 3d0 -1d0 0d0))
         (sol (clautolisp.cador::circle-ttt te c2 c3)))
    (is (not (null sol)))
    (when sol
      (is (< (abs (first (car sol))) 1d-3))          ; centre x = 0
      (is (< (abs (second (car sol))) 1d-3))         ; centre y = 0
      (is (< (abs (- (cdr sol) 1d0)) 1d-3)))))        ; radius 1

(test circle-ttt-two-ellipses-stays-deferred
  ;; Two or three ellipse targets in Ttt are still NIL (the harder multi-parameter
  ;; conic case); the command then reports "no tangent circle" rather than erroring.
  (let ((e1 (list :ellipse 0d0 0d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 10d0))
        (e2 (list :ellipse 0d0 30d0 20d0 0d0 0d0 10d0 0d0 (* 2d0 pi) 0d0 20d0))
        (l1 (list :line 0d0 0d0 10d0 0d0 5d0 -1d0)))
    (is (null (clautolisp.cador::circle-ttt e1 e2 l1)))))

(test command-circle-ttr-tangent-to-an-ellipse
  ;; End to end: an ELLIPSE entity (centre origin, major (20,0), ratio 0.5) and the
  ;; line y=20; a radius-5 circle tangent to both, chosen near the ellipse top, at (0,15).
  (let ((mock (make-cador)))
    (clautolisp.cador::%command-entity
     mock (list (cons 0 "ELLIPSE") (cons 100 "AcDbEntity") (cons 100 "AcDbEllipse")
                (cons 8 "0") (cons 10 (list 0.0d0 0.0d0 0.0d0))
                (cons 11 (list 20.0d0 0.0d0 0.0d0)) (cons 40 0.5d0)
                (cons 41 0.0d0) (cons 42 (* 2d0 pi))))
    (clautolisp.autolisp-host:host-command mock '("._line" "-10,20" "10,20" ""))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "0,10" "0,20" "5"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (first c)) 1d-3))
        (is (< (abs (- (second c) 15.0d0)) 1d-3)))
      (is (< (abs (- 5.0d0 (%ct-group data 40))) 1d-3)))))

(test circle-ttr-two-ellipses-circular-case-matches-known-circle
  ;; Two ellipse-circles (ratio 1) r3 at (0,0) and (10,0); a radius-4 circle
  ;; externally tangent to both is centred (5, +/-sqrt(24)). Picks near the tops
  ;; choose the +y one. Cross-checks the ellipse+ellipse solver on a configuration
  ;; whose answer a circle+circle solve also gives.
  (let* ((e1 (list :ellipse 0d0 0d0 3d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 0d0 3d0))
         (e2 (list :ellipse 10d0 0d0 3d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 10d0 3d0))
         (c (clautolisp.cador::circle-ttr e1 e2 4d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (- (first c) 5d0)) 1d-3))
      (is (< (abs (- (second c) (sqrt 24d0))) 1d-3))
      (is (%ct-tangent-to-ellipse-p c 4d0 0d0 0d0 3d0 0d0 0d0 3d0))
      (is (%ct-tangent-to-ellipse-p c 4d0 10d0 0d0 3d0 0d0 0d0 3d0)))))

(test circle-ttr-two-ellipses-generic-is-tangent-to-both
  ;; Two wide flat ellipses stacked with an 18-unit vertical gap (facing vertices
  ;; at y=6 and y=24); a radius-9 circle fits between, centred (0,15), tangent to
  ;; each at its facing vertex. Picks in the gap choose it.
  (let* ((e1 (list :ellipse 0d0 0d0 16d0 0d0 0d0 6d0 0d0 (* 2d0 pi) 0d0 6d0))
         (e2 (list :ellipse 0d0 30d0 16d0 0d0 0d0 6d0 0d0 (* 2d0 pi) 0d0 24d0))
         (c (clautolisp.cador::circle-ttr e1 e2 9d0)))
    (is (not (null c)))
    (when c
      (is (< (abs (first c)) 1d-2))
      (is (< (abs (- (second c) 15d0)) 1d-2))
      (is (%ct-tangent-to-ellipse-p c 9d0 0d0 0d0 16d0 0d0 0d0 6d0))
      (is (%ct-tangent-to-ellipse-p c 9d0 0d0 30d0 16d0 0d0 0d0 6d0)))))

(test circle-ttr-two-ellipses-far-apart-returns-nil
  ;; No radius-1 circle can touch two ellipses 1000 apart: NIL, not an error.
  (let ((e1 (list :ellipse 0d0 0d0 5d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 0d0 3d0))
        (e2 (list :ellipse 1000d0 0d0 5d0 0d0 0d0 3d0 0d0 (* 2d0 pi) 1000d0 3d0)))
    (is (null (clautolisp.cador::circle-ttr e1 e2 1d0)))))

(test command-circle-ttr-tangent-to-two-ellipses
  ;; End to end: two ELLIPSE entities (wide flat, ratio 0.375, centres (0,0) and
  ;; (0,30)); a radius-9 circle tangent to both in the gap, centred (0,15).
  (let ((mock (make-cador)))
    (dolist (cen '((0.0d0 0.0d0 0.0d0) (0.0d0 30.0d0 0.0d0)))
      (clautolisp.cador::%command-entity
       mock (list (cons 0 "ELLIPSE") (cons 100 "AcDbEntity") (cons 100 "AcDbEllipse")
                  (cons 8 "0") (cons 10 cen)
                  (cons 11 (list 16.0d0 0.0d0 0.0d0)) (cons 40 0.375d0)
                  (cons 41 0.0d0) (cons 42 (* 2d0 pi)))))
    (clautolisp.autolisp-host:host-command mock '("._clal-circle-ttr" "0,6" "0,24" "9"))
    (let ((data (%ct-last-data mock)))
      (is (string= "CIRCLE" (autolisp-string-value (%ct-group data 0))))
      (let ((c (%ct-group data 10)))
        (is (< (abs (first c)) 1d-2))
        (is (< (abs (- (second c) 15.0d0)) 1d-2)))
      (is (< (abs (- 9.0d0 (%ct-group data 40))) 1d-2)))))

;;; --- ACAD_TABLE entities (deferred-acad-table-and-field) --------------------

(defun %find-table-entity (host)
  "The first ACAD_TABLE entity in HOST's active drawing, or NIL."
  (let ((found nil))
    (clautolisp.drawing:map-entities
     (lambda (e)
       (when (and (null found)
                  (string-equal (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e)))
                                "ACAD_TABLE"))
         (setf found e)))
     (clautolisp.cador::cador-active-drawing host))
    found))

(test command-table-creates-a-grid-backed-acad-table
  ;; TABLE builds an ACAD_TABLE whose backing block carries the grid lines and a
  ;; TEXT per filled cell; a 3x2 table => (3+1)+(2+1)=7 grid lines.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._table" "3" "2" "40" "10" "0" "0" "Data" "A" "B" "C" "D" "E" "F"))
    (let ((tbl (%find-table-entity mock)))
      (is (not (null tbl)))
      (when tbl
        (let ((data (clautolisp.drawing:entity-handle-data tbl)))
          (is (= 2 (clautolisp.cador::%table-nrows data)))
          (is (= 3 (clautolisp.cador::%table-ncols data)))
          (is (cl:equal "Standard" (clautolisp.cador::%table-group data 7 nil)))
          ;; cells filled row-major
          (is (cl:equal "A" (clautolisp.cador::%table-get-cell tbl 0 0)))
          (is (cl:equal "F" (clautolisp.cador::%table-get-cell tbl 1 2)))
          ;; backing block: 7 grid lines + 6 cell texts = 13 members
          (let* ((blk (clautolisp.cador::%table-blockname data))
                 (members (clautolisp.drawing:block-entities
                           (clautolisp.cador::cador-active-drawing mock) blk))
                 (lines (count "LINE" members :key (lambda (e) (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e)))) :test #'string-equal))
                 (texts (count "TEXT" members :key (lambda (e) (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e)))) :test #'string-equal)))
            (is (= 7 lines))
            (is (= 6 texts))))))))

(test command-table-set-cell-updates-text-and-block
  ;; %table-set-cell rewrites a cell and regenerates: an empty cell gains a TEXT.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._table" "2" "2" "30" "8" "0" "0"))
    (let ((tbl (%find-table-entity mock)))
      (is (not (null tbl)))
      (when tbl
        ;; no cell text yet -> only the 3+3 = 6 grid lines in the block
        (let* ((data (clautolisp.drawing:entity-handle-data tbl))
               (blk (clautolisp.cador::%table-blockname data)))
          (is (= 0 (count "TEXT"
                          (clautolisp.drawing:block-entities
                           (clautolisp.cador::cador-active-drawing mock) blk)
                          :key (lambda (e) (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e)))) :test #'string-equal)))
          (clautolisp.cador::%table-set-cell mock tbl 1 0 "Total")
          (is (cl:equal "Total" (clautolisp.cador::%table-get-cell tbl 1 0)))
          (is (= 1 (count "TEXT"
                          (clautolisp.drawing:block-entities
                           (clautolisp.cador::cador-active-drawing mock) blk)
                          :key (lambda (e) (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e)))) :test #'string-equal))))))))

(test command-tabledit-edits-a-cell-of-the-picked-table
  ;; -TABLEDIT <point> <row> <col> <text> selects the ACAD_TABLE at <point> and sets the
  ;; 0-based cell, regenerating the block.  A 2x2 table at (0,0) cw40 rh10 spans
  ;; X [0,80] Y [0,-20]; (40,-10) is its centre, on the inner grid lines.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._table" "2" "2" "40" "10" "0" "0"))
    (let ((tbl (%find-table-entity mock)))
      (is (not (null tbl)))
      (when tbl
        ;; the canvas click selects the table (pixel pick tolerance); headless we set
        ;; the current pick directly, which the command falls back to
        (setf (clautolisp.cador::cador-last-pick mock) tbl)
        (clautolisp.autolisp-host:host-command mock '("._-tabledit" "40,-10" "1" "0" "Total"))
        (is (cl:equal "Total" (clautolisp.cador::%table-get-cell tbl 1 0)))
        (let* ((data (clautolisp.drawing:entity-handle-data tbl))
               (blk (clautolisp.cador::%table-blockname data)))
          (is (= 1 (count "TEXT"
                          (clautolisp.drawing:block-entities
                           (clautolisp.cador::cador-active-drawing mock) blk)
                          :key (lambda (e) (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e))))
                          :test #'string-equal))))
        ;; TABLEDIT (no dash) is the same command
        (clautolisp.autolisp-host:host-command mock '("._tabledit" "40,-10" "0" "1" "Hdr"))
        (is (cl:equal "Hdr" (clautolisp.cador::%table-get-cell tbl 0 1)))
        ;; an out-of-range cell is a no-op (leaves the table unchanged)
        (clautolisp.autolisp-host:host-command mock '("._-tabledit" "40,-10" "9" "9" "X"))
        (is (cl:equal "Total" (clautolisp.cador::%table-get-cell tbl 1 0)))))))

(test command-table-merges-and-unmerges-cells
  ;; CLAL-TABLEMERGE merges a cell range (clautolisp extension): the grid edges interior
  ;; to the merge are dropped and the merged region draws only its anchor cell's text.
  ;; A 2x2 table at (0,0) cw40 rh10 spans X [0,80] Y [0,-20]; (40,-10) is its centre.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._table" "2" "2" "40" "10" "0" "0"))
    (let ((tbl (%find-table-entity mock)))
      (is (not (null tbl)))
      (when tbl
        (clautolisp.cador::%table-set-cell mock tbl 0 0 "M")
        (let ((blk (clautolisp.cador::%table-blockname
                    (clautolisp.drawing:entity-handle-data tbl))))
          (flet ((count-kind (k)
                   (count k (clautolisp.drawing:block-entities
                             (clautolisp.cador::cador-active-drawing mock) blk)
                          :key (lambda (e) (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e))))
                          :test #'string-equal)))
            ;; a plain 2x2: 3+3 = 6 grid lines, one anchor text
            (is (= 6 (count-kind "LINE")))
            (is (= 1 (count-kind "TEXT")))
            ;; merge the whole 2x2 through the command (the point selects the table)
            (setf (clautolisp.cador::cador-last-pick mock) tbl)
            (clautolisp.autolisp-host:host-command
             mock '("._clal-tablemerge" "40,-10" "0" "0" "1" "1"))
            ;; group 301 records the normalised range
            (is (cl:equal '((0 0 1 1))
                          (clautolisp.cador::%table-merges
                           (clautolisp.drawing:entity-handle-data tbl))))
            ;; the two interior grid boundaries are gone -> only the 4 outer lines
            (is (= 4 (count-kind "LINE")))
            ;; text in a covered (non-anchor) cell does not draw; only the anchor shows
            (clautolisp.cador::%table-set-cell mock tbl 1 1 "X")
            (is (= 1 (count-kind "TEXT")))
            ;; a single-cell range is rejected (no-op)
            (clautolisp.autolisp-host:host-command
             mock '("._clal-tablemerge" "40,-10" "0" "0" "0" "0"))
            (is (= 1 (length (clautolisp.cador::%table-merges
                              (clautolisp.drawing:entity-handle-data tbl)))))
            ;; unmerge through the command restores the full grid and both texts
            (clautolisp.autolisp-host:host-command
             mock '("._clal-tableunmerge" "40,-10" "0" "0"))
            (is (null (clautolisp.cador::%table-merges
                       (clautolisp.drawing:entity-handle-data tbl))))
            (is (= 6 (count-kind "LINE")))
            (is (= 2 (count-kind "TEXT")))))))))

(test command-table-round-trips-through-dxf
  ;; The ACAD_TABLE entity and its cell data survive a DXF write/read.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command
     mock '("._table" "2" "2" "40" "10" "0" "0" "Data" "P" "Q" "R" "S"))
    (uiop:with-temporary-file (:pathname p :type "dxf")
      (clautolisp.drawing:write-drawing
       (clautolisp.cador::cador-active-drawing mock) p :format :dxf-ascii)
      (let ((d2 (clautolisp.drawing:read-drawing p))
            (found nil))
        (clautolisp.drawing:map-entities
         (lambda (e)
           (when (string-equal (cdr (assoc 0 (clautolisp.drawing:entity-handle-data e)))
                               "ACAD_TABLE")
             (setf found e)))
         d2)
        (is (not (null found)))
        (when found
          (let ((data (clautolisp.drawing:entity-handle-data found)))
            (is (= 2 (clautolisp.cador::%table-nrows data)))
            (is (= 2 (clautolisp.cador::%table-ncols data)))
            (is (cl:equal "S" (clautolisp.cador::%table-get-cell found 1 1)))))))))

;;; --- ENTMAKE / ENTMAKEX of symbol-table records ------------------
;;; entmake-symbol-table-records: a (0 . <table>) form carrying the
;;; (100 . "AcDbSymbolTableRecord") marker adds a ROW to that table
;;; (keyed by its group-2 name), found by TBLSEARCH / TBLNEXT; ENTMAKEX
;;; returns the new record's ename. Vendor-agreed (chapter 25 case 0).

(defun %em-tbl (mock type subclass name)
  (clautolisp.autolisp-host:host-entmake
   mock (cl:list (cl:cons 0 type) (cl:cons 100 "AcDbSymbolTableRecord")
                 (cl:cons 100 subclass) (cl:cons 2 name) (cl:cons 70 0))))

(defun %al-string-value (v)
  (if (cl:stringp v) v (clautolisp.autolisp-runtime:autolisp-string-value v)))

(defun %view-name (view)
  (let ((pair (cl:assoc 2 view)))
    (cl:and pair (%al-string-value (cl:cdr pair)))))

(test entmake-layer-record-is-found-by-tblsearch-and-tblnext
  (let ((mock (make-cador)))
    (is (not (cl:null (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "WALLS"))))
    (is (not (cl:null (clautolisp.autolisp-host:host-tblsearch mock "LAYER" "WALLS"))))
    ;; symbol-table keys are case-insensitive, as on the vendors
    (is (not (cl:null (clautolisp.autolisp-host:host-tblsearch mock "LAYER" "walls"))))
    (let ((found nil))
      (cl:loop for rec = (clautolisp.autolisp-host:host-tblnext mock "LAYER" :rewind t)
                 then (clautolisp.autolisp-host:host-tblnext mock "LAYER")
               for i from 0 below 500 while rec
               do (when (cl:equalp "WALLS" (%view-name rec)) (cl:setf found t)))
      (is (not (cl:null found))))))

(test entmakex-style-record-returns-a-resolvable-ename
  (let ((mock (make-cador)))
    (let ((e (clautolisp.autolisp-host:host-entmakex
              mock '((0 . "STYLE") (100 . "AcDbSymbolTableRecord")
                     (100 . "AcDbTextStyleTableRecord") (2 . "TITLE") (70 . 0)))))
      (is (not (cl:null e)))
      ;; the returned ename feeds entget and names the new record
      (let ((view (clautolisp.autolisp-host:host-entget mock e)))
        (is (cl:equalp "TITLE" (%view-name view))))
      (is (not (cl:null (clautolisp.autolisp-host:host-tblsearch mock "STYLE" "TITLE")))))))

(test entmake-table-record-without-a-name-group-fails
  (let ((mock (make-cador)))
    ;; no group 2 -> a row has no identity -> nil (a failed entmake)
    (is (cl:null (clautolisp.autolisp-host:host-entmake
                  mock '((0 . "LAYER") (100 . "AcDbSymbolTableRecord")
                         (100 . "AcDbLayerTableRecord") (70 . 0)))))))

(test entmake-layer-without-the-marker-is-not-a-table-row
  (let ((mock (make-cador)))
    ;; no AcDbSymbolTableRecord marker -> falls through to the ordinary
    ;; object path, so TBLSEARCH does not find it (old behaviour, kept)
    (clautolisp.autolisp-host:host-entmake
     mock '((0 . "LAYER") (2 . "NOMARK") (70 . 0)))
    (is (cl:null (clautolisp.autolisp-host:host-tblsearch mock "LAYER" "NOMARK")))))

(test entmake-covers-every-creatable-symbol-table-kind
  (let ((mock (make-cador)))
    (dolist (row '(("LTYPE"    "AcDbLinetypeTableRecord"  "DASHED")
                   ("VIEW"     "AcDbViewTableRecord"      "TOP")
                   ("UCS"      "AcDbUCSTableRecord"       "MYUCS")
                   ("VPORT"    "AcDbViewportTableRecord"  "MYVP")
                   ("DIMSTYLE" "AcDbDimStyleTableRecord"  "MYDIM")))
      (cl:destructuring-bind (type subclass name) row
        (is (not (cl:null (%em-tbl mock type subclass name))) "entmake ~A" type)
        (is (not (cl:null (clautolisp.autolisp-host:host-tblsearch mock type name)))
            "tblsearch ~A ~A" type name)))))

(test entity-created-on-an-entmade-layer-resolves
  (let ((mock (make-cador)))
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "WALLS")
    (let ((e (clautolisp.autolisp-host:host-entmakex
              mock '((0 . "LINE") (100 . "AcDbEntity") (8 . "WALLS")
                     (100 . "AcDbLine") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))))
      (is (not (cl:null e)))
      (let ((view (clautolisp.autolisp-host:host-entget mock e)))
        (is (cl:equalp "WALLS" (%al-string-value (cl:cdr (cl:assoc 8 view)))))))
    (is (not (cl:null (clautolisp.autolisp-host:host-tblsearch mock "LAYER" "WALLS"))))))

;;; --- host-table-entries (backs VLE-TABLE-LIST / VLE-TABLE-LIST-ALL) ---

(defun %cl-names (entries)
  (cl:mapcar #'%al-string-value entries))

(test table-entries-names-exclude-anonymous-and-are-sorted
  (let ((mock (make-cador)))
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "ZEBRA")
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "ALPHA")
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "*ANON")
    (let ((names (%cl-names (clautolisp.autolisp-host:host-table-entries
                             mock "LAYER" :as-names t))))
      ;; the two real layers are listed, the anonymous one is not
      (is (not (cl:null (cl:member "ALPHA" names :test #'cl:string=))))
      (is (not (cl:null (cl:member "ZEBRA" names :test #'cl:string=))))
      (is (cl:null (cl:member "*ANON" names :test #'cl:string=)))
      ;; name-sorted, as HOST-TBLNEXT walks
      (is (cl:equal names (cl:sort (cl:copy-list names) #'cl:string<))))))

(test table-entries-list-all-includes-anonymous
  (let ((mock (make-cador)))
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "VISIBLE")
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "*ANON")
    (let ((all (%cl-names (clautolisp.autolisp-host:host-table-entries
                           mock "LAYER" :include-anonymous t :as-names t))))
      (is (not (cl:null (cl:member "VISIBLE" all :test #'cl:string=))))
      (is (not (cl:null (cl:member "*ANON" all :test #'cl:string=)))))))

(test table-entries-enames-resolve-to-the-records
  (let ((mock (make-cador)))
    (%em-tbl mock "STYLE" "AcDbTextStyleTableRecord" "TITLE")
    (%em-tbl mock "STYLE" "AcDbTextStyleTableRecord" "NOTES")
    ;; AS-NAMES nil yields ENAMEs; each must entget back to its record name
    (let* ((enames (clautolisp.autolisp-host:host-table-entries mock "STYLE"))
           (got (cl:loop for e in enames
                         for view = (clautolisp.autolisp-host:host-entget mock e)
                         collect (%view-name view))))
      (is (not (cl:null (cl:member "TITLE" got :test #'cl:string=))))
      (is (not (cl:null (cl:member "NOTES" got :test #'cl:string=)))))))

(test table-entries-of-an-untouched-table-has-no-made-entries
  (let ((mock (make-cador)))
    ;; UCS gets no records here, so nothing we made is listed
    (is (cl:null (cl:member "MYUCS"
                            (%cl-names (clautolisp.autolisp-host:host-table-entries
                                        mock "UCS" :as-names t))
                            :test #'cl:string=)))))

(test vle-table-list-builtin-delegates-to-the-host
  ;; End-to-end: the AutoLISP builtins (arity 2, REQUIRE-SYMBOL-TABLE-NAME,
  ;; AUTOLISP-TRUE-P) over a cador host bound as the default runtime host.
  (let ((mock (make-cador)))
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "WALLS")
    (%em-tbl mock "LAYER" "AcDbLayerTableRecord" "*ANON")
    (let ((clautolisp.autolisp-runtime:*default-runtime-host* mock))
      (let ((names (%cl-names
                    (clautolisp.autolisp-builtins-core::builtin-vle-table-list
                     (clautolisp.autolisp-runtime:make-autolisp-string "LAYER")
                     'cl:t)))
            (all (%cl-names
                  (clautolisp.autolisp-builtins-core::builtin-vle-table-list-all
                   (clautolisp.autolisp-runtime:make-autolisp-string "LAYER")
                   'cl:t))))
        (is (not (cl:null (cl:member "WALLS" names :test #'cl:string=))))
        (is (cl:null (cl:member "*ANON" names :test #'cl:string=)))
        (is (not (cl:null (cl:member "*ANON" all :test #'cl:string=))))))))

;;; cecolor-not-applied-to-new-entities -- a command-created entity takes the
;;; current CECOLOR as group 62 (an explicit ACI 1..255); BYLAYER / BYBLOCK leave
;;; no 62, so the entity is BYLAYER / BYBLOCK by absence.

(test command-entity-takes-cecolor-as-group-62
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-setvar mock "CECOLOR" 1)
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "5,5" ""))
    (is (eql 1 (%ct-group (%ct-last-data mock) 62)))
    (clautolisp.autolisp-host:host-command mock '("._circle" "2,2" "1"))
    (is (eql 1 (%ct-group (%ct-last-data mock) 62)))))

(test command-entity-bylayer-cecolor-stores-no-group-62
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-setvar mock "CECOLOR" "BYLAYER")
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "5,5" ""))
    (is (null (%ct-group (%ct-last-data mock) 62)))))
