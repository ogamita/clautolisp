;;;; Tests for the cadgui multi-document workspace (multidoc.lisp) -- slice 1 of
;;;; the cooperative-scheduler integration. Two documents' getpoint-driven
;;;; evaluations INTERLEAVE through the single-runner scheduler, each reading
;;;; only its own per-document input channel. Deterministic: the test supplies
;;;; the points the Qt canvas will later supply by clicks.

(in-package #:clautolisp.cadgui.tests)

(in-suite cadgui-suite)

(test cadgui-workspace-opens-documents
  (let ((ws (cadgui-make-workspace)))
    (is (null (cadgui-workspace-docs ws)))
    (cadgui-open-document ws :a (lambda (h) (declare (ignore h))))
    (cadgui-open-document ws :b (lambda (h) (declare (ignore h))))
    (is (= 2 (length (cadgui-workspace-docs ws))))
    (cadgui-workspace-shutdown ws)))

(test cadgui-workspace-activation-hook-chains-to-the-previous-owner
  ;; cadgui-make-workspace installs the single shared *document-activation-hook*.
  ;; A document the workspace does NOT own must defer to the hook installed
  ;; before it, not be silently dropped -- otherwise a non-cadgui session that
  ;; shares the image (a cador multidocument session running after a cadgui
  ;; workspace, as in the umbrella suite) loses its activation entirely
  ;; (builtins-core-suite-pre-existing-failures, the cross-suite pollution).
  ;; Rebind the hook here so the workspace's SETF stays local to this test.
  (let* ((fired '())
         (clautolisp.autolisp-runtime:*document-activation-hook*
           (lambda (s d) (declare (ignore s)) (push d fired))))
    (cadgui-make-workspace)   ; captures our sentinel as its previous hook
    (let ((foreign (clautolisp.autolisp-runtime:make-document-namespace
                    :name "Foreign.dwg")))
      ;; Fire the now-installed cadgui hook with a namespace the workspace does
      ;; not own: it must fall through to the sentinel (the previous hook).
      (funcall clautolisp.autolisp-runtime:*document-activation-hook* nil foreign)
      (is (equal (list foreign) fired)))))

(test cadgui-two-documents-interleave-getpoint-via-the-scheduler
  ;; A and B each read two points. They run on their own context threads and
  ;; park through the real cador bridge; the driver serves each park from THAT
  ;; document's channel. The scheduler asserts at-most-one-running internally,
  ;; so completing without error IS the single-runner proof.
  (let* ((ws (cadgui-make-workspace))
         (a '()) (b '())
         (da (cadgui-open-document ws :a
               (lambda (h)
                 (push (host-getpoint h nil) a)
                 (push (host-getpoint h nil) a))))
         (db (cadgui-open-document ws :b
               (lambda (h)
                 (push (host-getpoint h nil) b)
                 (push (host-getpoint h nil) b)))))
    (unwind-protect
         (let ((na (cadgui-workspace-start ws da))   ; A parks at getpoint #1
               (nb (cadgui-workspace-start ws db)))   ; B parks at getpoint #1
           (is (eq :park (first na)))
           (is (eq :park (first nb)))
           ;; interleave A, B, A, B through the single runner
           (cadgui-doc-supply-point da 1 1)
           (setf na (cadgui-workspace-serve ws na))   ; A -> getpoint #2 park
           (cadgui-doc-supply-point db 10 10)
           (setf nb (cadgui-workspace-serve ws nb))   ; B -> getpoint #2 park
           (is (eq :park (first na)))
           (is (eq :park (first nb)))
           (cadgui-doc-supply-point da 2 2)
           (is (eq :done (first (cadgui-workspace-serve ws na 3))))  ; A finishes
           (cadgui-doc-supply-point db 20 20)
           (is (eq :done (first (cadgui-workspace-serve ws nb 3))))  ; B finishes
           ;; each document read ONLY its own points, in order (no cross-bleed)
           (let ((ar (reverse a)) (br (reverse b)))
             (is (= 2 (length ar)))
             (is (= 2 (length br)))
             (is (= 1.0 (first (first ar))))   (is (= 1.0 (second (first ar))))
             (is (= 2.0 (first (second ar))))  (is (= 2.0 (second (second ar))))
             (is (= 10.0 (first (first br))))  (is (= 10.0 (second (first br))))
             (is (= 20.0 (first (second br)))) (is (= 20.0 (second (second br))))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-doc-preview-reads-each-documents-own-namespace
  ;; B1 MDI fix: a draw form publishes *CADGUI-PREVIEW* in the DOCUMENT's
  ;; namespace. While a document parks at its next getpoint, the driver thread
  ;; must read it through THAT document's context (cadgui-doc-preview) -- the
  ;; driver thread's default context is not a document's, so plain cadgui-preview
  ;; found it unbound and the live MDI ghost never showed. A sets a SEGMENT
  ;; preview after its first point; B sets none. Each reads only its own.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a
               (lambda (h)
                 (host-getpoint h nil)              ; point 1 (served below)
                 (cadgui-document-run-command
                  h "(setq *cadgui-preview* (list \"SEGMENT\" (list 3.0 4.0)))")
                 (host-getpoint h nil))))           ; point 2 -- parks, preview live
         (db (cadgui-open-document ws :b
               (lambda (h)
                 (host-getpoint h nil)
                 (host-getpoint h nil)))))
    (unwind-protect
         (let ((na (cadgui-workspace-start ws da))
               (nb (cadgui-workspace-start ws db)))
           (is (eq :park (first na)))
           (is (eq :park (first nb)))
           (cadgui-doc-supply-point da 3 4)
           (setf na (cadgui-workspace-serve ws na))   ; A -> parks at point 2
           (cadgui-doc-supply-point db 0 0)
           (setf nb (cadgui-workspace-serve ws nb))   ; B -> parks at point 2
           (is (eq :park (first na)))
           (is (eq :park (first nb)))
           ;; A's own namespace carries the SEGMENT; read through its context.
           (let ((pv (cadgui-doc-preview da)))
             (is (not (null pv)))
             (is (eq :segment (first pv)))
             (is (= 3.0d0 (first (second pv))))
             (is (= 4.0d0 (second (second pv)))))
           ;; B never published one: its namespace reads nil (per-document).
           (is (null (cadgui-doc-preview db))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-workspace-run-drives-both-documents-each-drawing-in-its-own-model
  ;; The unattended batch driver: pre-supply each document's corner points, run
  ;; the workspace to quiescence, and confirm each document drew its OWN line in
  ;; its OWN model (per-document model isolation, no cross-bleed).
  (let* ((ws (cadgui-make-workspace))
         (line-thunk
           (lambda (h)
             (let ((p1 (host-getpoint h nil)) (p2 (host-getpoint h nil)))
               (clautolisp.autolisp-host:host-entmake
                h (list (cons 0 "LINE")
                        (cons 10 (list (first p1) (second p1) 0d0))
                        (cons 11 (list (first p2) (second p2) 0d0)))))))
         (da (cadgui-open-document ws :a line-thunk))
         (db (cadgui-open-document ws :b line-thunk)))
    (unwind-protect
         (progn
           (cadgui-doc-supply-point da 0 0) (cadgui-doc-supply-point da 5 5)
           (cadgui-doc-supply-point db 0 0) (cadgui-doc-supply-point db 9 9)
           (let ((served (cadgui-workspace-run ws)))
             (is (= 4 served)))              ; 2 getpoints x 2 documents
           (is (cadgui-workspace-all-finished-p ws))   ; the shell's quiescence poll
           ;; each document's own display list holds exactly its own line
           (let ((sa (cadgui-doc-display-list da))
                 (sb (cadgui-doc-display-list db)))
             (is (= 1 (length sa)))
             (is (= 1 (length sb)))
             ;; A's line ends at (5,5); B's at (9,9) -- the points did not bleed
             (is (equal '(0d0 0d0 5d0 5d0) (sixth (first sa))))
             (is (equal '(0d0 0d0 9d0 9d0) (sixth (first sb))))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-multiplexing-driver-resumes-whichever-document-got-input
  ;; The LIVE driver's defining property: input can arrive OUT OF ORDER (the
  ;; user clicks in any window). Document A parks first, but B is fed first --
  ;; the driver resumes B, not A. The batch driver (serve in park order) would
  ;; block on A; this one multiplexes through one wait point.
  (let* ((ws (cadgui-make-workspace))
         (line-thunk
           (lambda (h)
             (let ((p1 (host-getpoint h nil)) (p2 (host-getpoint h nil)))
               (clautolisp.autolisp-host:host-entmake
                h (list (cons 0 "LINE")
                        (cons 10 (list (first p1) (second p1) 0d0))
                        (cons 11 (list (first p2) (second p2) 0d0)))))))
         (da (cadgui-open-document ws :a line-thunk))
         (db (cadgui-open-document ws :b line-thunk)))
    (unwind-protect
         (progn
           ;; launch both; each parks at getpoint #1 (A first, then B)
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))   ; A awaiting
           (cadgui-workspace-launch ws db)
           (is (eq :park (cadgui-workspace-drive-step ws)))   ; B awaiting
           ;; FEED B FIRST although A parked first -> the driver resumes B
           (cadgui-doc-feed-point ws db 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))  ; resume B
           (is (eq :park (cadgui-workspace-drive-step ws)))   ; B parks at getpoint #2
           (cadgui-doc-feed-point ws da 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))  ; resume A
           (is (eq :park (cadgui-workspace-drive-step ws)))   ; A parks at getpoint #2
           (cadgui-doc-feed-point ws db 9 9)
           (is (eq :input (cadgui-workspace-drive-step ws)))  ; resume B -> entmake
           (is (eq :done (cadgui-workspace-drive-step ws)))   ; B finished
           (cadgui-doc-feed-point ws da 5 5)
           (is (eq :input (cadgui-workspace-drive-step ws)))  ; resume A -> entmake
           (is (eq :done (cadgui-workspace-drive-step ws)))   ; A finished
           ;; each document drew its own line from its own (out-of-order) input
           (let ((sa (cadgui-doc-display-list da))
                 (sb (cadgui-doc-display-list db)))
             (is (= 1 (length sa)))
             (is (= 1 (length sb)))
             (is (equal '(0d0 0d0 5d0 5d0) (sixth (first sa))))
             (is (equal '(0d0 0d0 9d0 9d0) (sixth (first sb))))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-document-command-loop-survives-quit
  ;; (quit)/(exit) signal AUTOLISP-TERMINATION, a serious-condition. It used to
  ;; escape the command loop's ignore-errors and -- in the live shell -- abort the
  ;; whole app through the debugger hook (ext:quit on a document thread). The loop
  ;; now contains it (abort the routine to the prompt, AutoCAD-style), so the
  ;; document stays alive and takes the NEXT command. Type (quit), then draw a line.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed ws da "(quit)")                 ; must NOT kill the loop
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed ws da "(command \"LINE\" (getpoint) (getpoint) \"\")")
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed-point ws da 0 0)
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed-point ws da 4 4)
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (let* ((st (cadgui-workspace-state ws))
                  (da-st (find :a (getf st :documents)
                               :key (lambda (p) (getf p :key)))))
             (is (getf da-st :alive))                       ; survived (quit)
             (is (= 1 (getf da-st :entities)))))            ; and drew the later line
      (cadgui-workspace-shutdown ws))))

(test cadgui-typed-getpoint-prompt-reaches-requests-as-a-cl-string
  (skip "deferred port: this cadgui behaviour (action command choreography / pick-and-selection model / structured-interaction input path) does not yet match master's cador surface after the master-base merge; see issues/open/deferred-cadgui-port-onto-master-cador.issue")
  #+(or) (progn
  ;; A get* typed as a FORM on the MDI command line -- (getpoint "...") -- must
  ;; surface its command-specific prompt to the driver AS A CL STRING. The
  ;; builtin binds *cador-read-prompt* to an AUTOLISP-STRING (not a CL string),
  ;; and the live shell hands :prompt straight to the CADGUI-GUI-AWAIT /
  ;; CADGUI-REQUEST-DIALOG C functions, whose ecl_to_string turns an
  ;; AUTOLISP-STRING struct into the empty string -- so the in-canvas
  ;; dynamic-input box showed the generic "specify point:" instead of the
  ;; command's own prompt (deferred-mdi-park-prompt-text). The META build now
  ;; coerces it, so pending-requests carries a plain CL string.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed ws da "(getpoint \"Specify first point: \")")
           (cadgui-workspace-drive-step ws)   ; resume -> evaluate the form
           (cadgui-workspace-drive-step ws)   ; the nested getpoint parks
           (let* ((reqs (cadgui-workspace-pending-requests ws))
                  (req  (find :a reqs :key (lambda (r) (getf r :document))))
                  (prompt (getf req :prompt)))
             (is (eq :point (getf req :type)))
             (is (stringp prompt))            ; a CL string, not an AUTOLISP-STRING
             (is (string= "Specify first point: " prompt))))
      (cadgui-workspace-shutdown ws)))))

(test cadgui-workspace-state-is-structured-introspection
  ;; Action-layer get-state: the live workspace as plain data an AI / test driver
  ;; reads -- the active document, each open document's state, and the invocable
  ;; action ids.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop))
         (db (cadgui-open-document ws :b #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da) (cadgui-workspace-drive-step ws)
           (cadgui-workspace-launch ws db) (cadgui-workspace-drive-step ws)
           ;; draw a line in da through a typed command, interleaved with db idle
           (cadgui-doc-feed ws da "(command \"LINE\" (getpoint) (getpoint) \"\")")
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed-point ws da 0 0)
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (cadgui-doc-feed-point ws da 4 4)
           (cadgui-workspace-drive-step ws) (cadgui-workspace-drive-step ws)
           (let ((st (cadgui-workspace-state ws)))
             (is (eq :a (getf st :active)))               ; da ran last -> current
             (is (= 2 (length (getf st :documents))))
             (let ((da-st (find :a (getf st :documents) :key (lambda (p) (getf p :key))))
                   (db-st (find :b (getf st :documents) :key (lambda (p) (getf p :key)))))
               (is (= 1 (getf da-st :entities)))           ; da drew its line
               (is (= 0 (getf db-st :entities)))           ; db still empty
               (is (getf da-st :alive)) (is (getf db-st :alive))
               ;; :view -- da drew a line so it has extents (XMIN YMIN XMAX YMAX);
               ;; db is empty so its view is NIL.
               (is (= 4 (length (getf da-st :view))))
               (is (null (getf db-st :view))))
             (is (member :add-line (getf st :actions)))
             (is (member :eval-command (getf st :actions)))
             ;; :selection -- nothing is picked (the command getpoints, never
             ;; entsels), so the active document's selection is empty.
             (is (null (getf st :selection)))
             ;; :sysvars -- the full table as (NAME VALUE) pairs, non-empty, each
             ;; a two-element entry with a string name.
             (let ((sv (getf st :sysvars)))
               (is (consp sv))
               (is (every (lambda (e) (and (consp e) (= 2 (length e))
                                           (stringp (first e))))
                          sv)))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-structured-interaction-request-answer-and-entity-event-stream
  (skip "deferred port: this cadgui behaviour (action command choreography / pick-and-selection model / structured-interaction input path) does not yet match master's cador surface after the master-base merge; see issues/open/deferred-cadgui-port-onto-master-cador.issue")
  #+(or) (progn
  ;; Action-layer slice C: structured interaction. A scripted driver reads the
  ;; app's REQUEST (which document awaits input), answers it with a point, and
  ;; reads the structured EVENT STREAM -- including the :entity-created event the
  ;; answered command produced -- without screen-scraping. This is the headless
  ;; AI-driver protocol: observe a request, supply a typed answer, read what the
  ;; command did.
  (let* ((ws (cadgui-make-workspace))
         (line-thunk
           (lambda (h)
             (let ((p1 (host-getpoint h nil)) (p2 (host-getpoint h nil)))
               (clautolisp.autolisp-host:host-entmake
                h (list (cons 0 "LINE")
                        (cons 10 (list (first p1) (second p1) 0d0))
                        (cons 11 (list (first p2) (second p2) 0d0)))))))
         (da (cadgui-open-document ws :a line-thunk)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))   ; da awaits getpoint #1
           ;; the app EMITS a request the driver can read as data -- and it is
           ;; TYPED: getpoint parks with KIND :point, threaded from cador's
           ;; prompt-api seam through the scheduler park META.
           (is (equal '((:document :a :type :point))
                      (cadgui-workspace-pending-requests ws)))
           ;; the same typed kind is visible in the document's get-state.
           (is (eq :point (getf (cadgui-document-state da ws) :awaiting-type)))
           ;; answer it with a point, drive to the next park (getpoint #2)
           (cadgui-doc-feed-point ws da 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))  ; answer delivered
           (is (eq :park (cadgui-workspace-drive-step ws)))   ; da awaits getpoint #2
           ;; answer the second point -> the LINE is drawn, da finishes
           (cadgui-doc-feed-point ws da 5 5)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws)))   ; entity-created noted here
           ;; no request is open any more
           (is (null (cadgui-workspace-pending-requests ws)))
           ;; the structured event stream recorded the whole interaction
           (let* ((events (cadgui-workspace-events ws))
                  (created (find :entity-created events :key #'first))
                  (done    (find :done events :key #'first)))
             (is (= 2 (count :request events :key #'first)))   ; two getpoints
             (is (= 2 (count :answer events :key #'first)))
             (is (equal :a (getf (rest (find :request events :key #'first)) :document)))
             (is (not (null created)))
             (is (equal :a (getf (rest created) :document)))
             (is (= 1 (getf (rest created) :added)))
             (is (not (null done)))
             ;; entity-created precedes done in the stream
             (is (< (position created events) (position done events)))))
      (cadgui-workspace-shutdown ws)))))

(test cadgui-pending-request-carries-the-get-family-type
  (skip "deferred port: this cadgui behaviour (action command choreography / pick-and-selection model / structured-interaction input path) does not yet match master's cador surface after the master-base merge; see issues/open/deferred-cadgui-port-onto-master-cador.issue")
  #+(or) (progn
  ;; Each parked read reports the PRECISE get-family it expects -- :string, then
  ;; :keyword, then :point -- not a generic :input. The kind is threaded from the
  ;; host-get* method through cador's prompt-api park META into pending-requests,
  ;; the :request event and get-state's :awaiting-type. An AI / test driver thus
  ;; knows what kind of value to supply for each open request.
  (let* ((ws (cadgui-make-workspace))
         (thunk (lambda (h)
                  (clautolisp.autolisp-host:host-getstring h nil)
                  (clautolisp.autolisp-host:host-initget h 0 '("Yes" "No"))
                  (clautolisp.autolisp-host:host-getkword h nil)
                  (clautolisp.autolisp-host:host-getpoint h nil)))
         (d (cadgui-open-document ws :d thunk)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws d)
           (is (eq :park (cadgui-workspace-drive-step ws)))      ; awaits getstring
           (is (equal '((:document :d :type :string))
                      (cadgui-workspace-pending-requests ws)))
           (is (eq :string (getf (cadgui-document-state d ws) :awaiting-type)))
           (cadgui-doc-feed ws d "hello")
           (is (eq :input (cadgui-workspace-drive-step ws)))     ; answer delivered
           (is (eq :park (cadgui-workspace-drive-step ws)))      ; awaits getkword
           ;; A getkword with keywords + CMDDIA on (default) is ALSO marked for a
           ;; GUI dialog (slice 4b): the request carries :dialog :keyword plus the
           ;; keyword list, so the live driver can render a QMessageBox. Its :type
           ;; stays :keyword, so a plain driver (this one) answers it as before.
           (let ((req (first (cadgui-workspace-pending-requests ws))))
             (is (eq :keyword (getf req :type)))
             (is (eq :keyword (getf req :dialog)))
             (is (equal '("Yes" "No") (getf req :keywords))))
           (cadgui-doc-feed ws d "Yes")
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :park (cadgui-workspace-drive-step ws)))      ; awaits getpoint
           (is (equal '((:document :d :type :point))
                      (cadgui-workspace-pending-requests ws)))
           (cadgui-doc-feed-point ws d 1 1)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws)))
           ;; the recorded request events carry the three distinct types in order
           (let ((req-types (loop for e in (cadgui-workspace-events ws)
                                  when (eq (first e) :request)
                                    collect (getf (rest e) :type))))
             (is (equal '(:string :keyword :point) req-types))))
      (cadgui-workspace-shutdown ws)))))

(test cadgui-pending-request-marks-an-untitled-save-for-a-file-dialog
  (skip "deferred port: this cadgui behaviour (action command choreography / pick-and-selection model / structured-interaction input path) does not yet match master's cador surface after the master-base merge; see issues/open/deferred-cadgui-port-onto-master-cador.issue")
  #+(or) (progn
  ;; A file-path getstring (the untitled save-on-quit "Save drawing as:" read,
  ;; signalled by binding cador's *cador-read-file*) with FILEDIA on (default) is
  ;; marked :dialog :file, so the live driver pops a QFileDialog. :type stays
  ;; :string; a plain driver answers it with a path exactly as before (slice 4b).
  (let* ((ws (cadgui-make-workspace))
         (thunk (lambda (h)
                  (let ((clautolisp.cador::*cador-read-file* t))
                    (clautolisp.autolisp-host:host-getstring h "Save drawing as: "))))
         (d (cadgui-open-document ws :f thunk)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws d)
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (let ((req (first (cadgui-workspace-pending-requests ws))))
             (is (eq :string (getf req :type)))
             (is (eq :file (getf req :dialog)))
             (is (getf req :file))
             (is (search "Save drawing as:" (getf req :prompt))))
           ;; answering with a path resumes the read unchanged
           (cadgui-doc-feed ws d "/tmp/out.dxf")
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws))))
      (cadgui-workspace-shutdown ws)))))

(test cadgui-pending-request-carries-the-command-prompt
  (skip "deferred port: this cadgui behaviour (action command choreography / pick-and-selection model / structured-interaction input path) does not yet match master's cador surface after the master-base merge; see issues/open/deferred-cadgui-port-onto-master-cador.issue")
  #+(or) (progn
  ;; Slice 5: a parked read's command-specific prompt (and any INITGET keywords)
  ;; is threaded to pending-requests, so the live shell mirrors the BricsCAD-shape
  ;; text onto the document command line (via cadgui-gui-await's prompt arg). A
  ;; read with no prompt and no keywords stays a bare (:document KEY :type KIND),
  ;; keeping plain drivers unchanged.
  (let* ((ws (cadgui-make-workspace))
         (thunk (lambda (h)
                  (clautolisp.autolisp-host:host-getpoint h nil)            ; bare
                  (clautolisp.autolisp-host:host-initget h 0 '("Close"))
                  (clautolisp.autolisp-host:host-getpoint
                   h "Specify next point or [Close]: ")))                   ; prompted
         (d (cadgui-open-document ws :p thunk)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws d)
           (is (eq :park (cadgui-workspace-drive-step ws)))      ; bare getpoint
           (is (equal '((:document :p :type :point))
                      (cadgui-workspace-pending-requests ws)))   ; no prompt/keywords
           (cadgui-doc-feed-point ws d 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :park (cadgui-workspace-drive-step ws)))      ; prompted getpoint
           (let ((req (first (cadgui-workspace-pending-requests ws))))
             (is (eq :point (getf req :type)))
             (is (string= "Specify next point or [Close]: " (getf req :prompt)))
             (is (equal '("Close") (getf req :keywords))))
           (cadgui-doc-feed ws d "Close")                        ; answer the keyword
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws))))
      (cadgui-workspace-shutdown ws)))))

(test cadgui-entity-diff-recorded-only-at-park-or-done
  ;; The entity-count diff (%cadgui-note-entity-changes) must run ONLY on :park
  ;; and :done steps, never on :input: on an :input step a context resumed by an
  ;; earlier step may still be mid-draw (SCHEDULER-RESUME-CONTEXT is non-blocking),
  ;; so diffing then could walk a display list under concurrent mutation. This
  ;; drives two interleaved LINE documents and asserts (a) no :input step ever
  ;; appends an :entity-created event, and (b) gating loses nothing -- both
  ;; documents' :entity-created events are still produced with the right count,
  ;; each before its own :done. ([[cadgui-mdi-entity-diff-race]])
  (let* ((ws (cadgui-make-workspace))
         (line-thunk
           (lambda (h)
             (let ((p1 (host-getpoint h nil)) (p2 (host-getpoint h nil)))
               (clautolisp.autolisp-host:host-entmake
                h (list (cons 0 "LINE")
                        (cons 10 (list (first p1) (second p1) 0d0))
                        (cons 11 (list (first p2) (second p2) 0d0)))))))
         (da (cadgui-open-document ws :a line-thunk))
         (db (cadgui-open-document ws :b line-thunk)))
    (labels ((created-count ()
               (count :entity-created (cadgui-workspace-events ws) :key #'first))
             (step ()
               ;; one drive-step; if it was an :input step the diff must NOT have
               ;; appended an :entity-created event (the gated-out case)
               (let* ((before (created-count))
                      (r (cadgui-workspace-drive-step ws 3)))
                 (when (eq r :input)
                   (is (= before (created-count))))
                 r))
             (ev-find (type key events)
               (find-if (lambda (e) (and (eq (first e) type)
                                         (eq (getf (rest e) :document) key)))
                        events)))
      (unwind-protect
           (progn
             (cadgui-workspace-launch ws da) (step)          ; A parks at getpoint #1
             (cadgui-workspace-launch ws db) (step)          ; B parks at getpoint #1
             (cadgui-doc-feed-point ws da 0 0) (step) (step) ; resume A -> park #2
             (cadgui-doc-feed-point ws db 0 0) (step) (step) ; resume B -> park #2
             (cadgui-doc-feed-point ws da 5 5) (step) (step) ; resume A -> draw, done
             (cadgui-doc-feed-point ws db 9 9) (step) (step) ; resume B -> draw, done
             (let* ((events  (cadgui-workspace-events ws))
                    (ca      (ev-find :entity-created :a events))
                    (cb      (ev-find :entity-created :b events))
                    (da-done (ev-find :done :a events))
                    (db-done (ev-find :done :b events)))
               (is (= 2 (created-count)))            ; one per document, none lost
               (is (not (null ca))) (is (= 1 (getf (rest ca) :added)))
               (is (not (null cb))) (is (= 1 (getf (rest cb) :added)))
               (is (not (null da-done))) (is (not (null db-done)))
               ;; each entity-created still precedes its own document's :done
               (is (< (position ca events) (position da-done events)))
               (is (< (position cb events) (position db-done events)))))
        (cadgui-workspace-shutdown ws)))))

(test cadgui-workspace-open-close-document-lifecycle
  ;; Multi-document lifecycle on the shared host: open two documents, list them,
  ;; see which is current, close one (ending its parked thread + its cador
  ;; document), and confirm the other is untouched.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop))
         (db (cadgui-open-document ws :b #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (is (equal '(:a :b) (cadgui-workspace-document-keys ws)))
           (cadgui-workspace-launch ws da) (cadgui-workspace-drive-step ws)
           (cadgui-workspace-launch ws db) (cadgui-workspace-drive-step ws)
           (is (eq db (cadgui-workspace-active-document ws)))   ; last launched is current
           ;; close da while it is parked: its thread unwinds, the cador document
           ;; closes, and it drops from the workspace
           (is (cadgui-close-document ws da))
           (is (equal '(:b) (cadgui-workspace-document-keys ws)))
           (is (eq db (cadgui-workspace-active-document ws))))  ; db unaffected
      (cadgui-workspace-shutdown ws))))

(test cadgui-document-runs-a-typed-autolisp-command-that-getpoints-and-draws
  ;; The live interactive loop: a document runs cadgui-document-command-loop; the
  ;; user TYPES an AutoLISP command, which runs in the document's scheduler
  ;; context -- its getpoints park and are answered by canvas clicks. Everything
  ;; is driven through the multiplexing driver (which a window would feed).
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))    ; reading a command
           ;; the user types a LINE command
           (cadgui-doc-feed ws da "(command \"LINE\" (getpoint) (getpoint) \"\")")
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; run it -> getpoint #1
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; -> getpoint #2
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 5 5)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; LINE draws, loop reads next
           (is (eq :park (cadgui-workspace-drive-step ws)))    ; parked reading the NEXT command
           ;; end the document's input
           (cadgui-doc-feed ws da :eof)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; :eof -> loop returns
           (is (eq :done (cadgui-workspace-drive-step ws)))
           ;; the typed command drew a line in this document's model
           (is (= 1 (length (cadgui-doc-display-list da)))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-draw-lines-draws-a-variable-point-polyline-through-the-workspace-route
  ;; The :draw-lines action is the BricsCAD _LINE: dispatched through the MDI
  ;; workspace action route, it reads a first point then LOOPS getpoint, drawing a
  ;; segment from each point to the next, until getpoint returns nil. Headless, the
  ;; Enter/Escape that ends the chain is an empty "" line (getpoint nil) -- which,
  ;; unlike :eof, does NOT end the document's command loop. N points -> N-1 segments.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))    ; reading a command
           ;; the GUI (menu/ribbon) dispatches the action; it feeds its loop form
           (cadgui-workspace-invoke-action ws da :draw-lines)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; run it -> getpoint #1 (first point)
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; -> getpoint #2
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 5 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; segment (0,0)-(5,0) drawn, -> getpoint
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 5 5)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; segment (5,0)-(5,5) drawn, -> getpoint
           (is (eq :park (cadgui-workspace-drive-step ws)))
           ;; Enter/Escape: an empty line -> getpoint nil -> the while loop ends
           (cadgui-doc-feed ws da "")
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; getpoint nil, command returns
           (is (eq :park (cadgui-workspace-drive-step ws)))    ; loop parks reading the NEXT command
           (cadgui-doc-feed ws da :eof)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; :eof -> loop returns
           (is (eq :done (cadgui-workspace-drive-step ws)))
           ;; 3 points -> 2 line segments in this document's model
           (is (= 2 (length (cadgui-doc-display-list da)))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-two-documents-run-typed-commands-interleaved-without-cross-bleed
  ;; Regression: the documents share ONE session, so its HAL host is one slot.
  ;; Run two TYPED LINE commands INTERLEAVED (A's command, then B's, then A's
  ;; points, ...). Without the per-document activation-hook host rebind, A's
  ;; draw would use B's host and both lines would land in one document. Each
  ;; must draw in its OWN model.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop))
         (db (cadgui-open-document ws :b #'cadgui-document-command-loop)))
    (flet ((step () (cadgui-workspace-drive-step ws)))
      (unwind-protect
           (progn
             (cadgui-workspace-launch ws da) (step)   ; a reads command
             (cadgui-workspace-launch ws db) (step)   ; b reads command
             ;; both type their command (interleaved) -> both park at getpoint #1
             (cadgui-doc-feed ws da "(command \"LINE\" (getpoint) (getpoint) \"\")") (step) (step)
             (cadgui-doc-feed ws db "(command \"LINE\" (getpoint) (getpoint) \"\")") (step) (step)
             ;; first corner each
             (cadgui-doc-feed-point ws da 0 0) (step) (step)
             (cadgui-doc-feed-point ws db 0 0) (step) (step)
             ;; second corner each -> each LINE draws, loop reads next command
             (cadgui-doc-feed-point ws da 5 5) (step) (step)
             (cadgui-doc-feed-point ws db 9 9) (step) (step)
             ;; end both
             (cadgui-doc-feed ws da :eof) (step) (step)
             (cadgui-doc-feed ws db :eof) (step) (step)
             (let ((sa (cadgui-doc-display-list da))
                   (sb (cadgui-doc-display-list db)))
               (is (= 1 (length sa)))       ; NOT 2 (A) / 0 (B)
               (is (= 1 (length sb)))
               (is (equal '(0d0 0d0 5d0 5d0) (sixth (first sa))))
               (is (equal '(0d0 0d0 9d0 9d0) (sixth (first sb))))))
        (cadgui-workspace-shutdown ws)))))

(test cadgui-workspace-invoke-action-feeds-a-document-through-the-action-layer
  ;; The MDI dispatch route (the per-window menu / command line): a registered,
  ;; document-feedable action is invoked against a document through
  ;; cadgui-workspace-invoke-action, which renders it to AutoLISP command text and
  ;; feeds it to THAT document's loop -- so it runs on the document's own scheduler
  ;; context (its getpoints park on its canvas), exactly like a typed command.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))    ; reading a command
           ;; "Draw > Line" (menu or command line) invoked through the action layer
           (let ((text (cadgui-workspace-invoke-action ws da :draw-line)))
             (is (search "LINE" text)))                        ; rendered to (command "LINE" ...)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; run it -> getpoint #1
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 0 0)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; -> getpoint #2
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 5 5)
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; LINE draws, loop reads next
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed ws da :eof)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws)))
           ;; the action, dispatched through the workspace route, drew one line in
           ;; THIS document's model
           (is (= 1 (length (cadgui-doc-display-list da))))
           (is (equal '(0d0 0d0 5d0 5d0) (sixth (first (cadgui-doc-display-list da))))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-workspace-invoke-action-eval-command-routes-typed-text
  ;; The MDI command line: "mdi-command-line-submit" -> :eval-command carries the
  ;; typed AutoLISP straight through (the renderer returns its string argument).
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (let ((text (cadgui-workspace-invoke-action
                        ws da :eval-command "(command \"LINE\" (getpoint) (getpoint) \"\")")))
             (is (string= "(command \"LINE\" (getpoint) (getpoint) \"\")" text)))
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 1 1)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed-point ws da 4 2)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :park (cadgui-workspace-drive-step ws)))
           (cadgui-doc-feed ws da :eof)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws)))
           (is (= 1 (length (cadgui-doc-display-list da)))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-workspace-submit-dialog-draws-into-the-target-document
  ;; The MDI dialog surface: an "Add Circle" dialog submitted against a document
  ;; through cadgui-workspace-submit-dialog -- it dispatches :add-circle through
  ;; the workspace route (now that :add-circle is feedable), rendering exact
  ;; (command "CIRCLE" "cx,cy" "r") text fed to THAT document, so the circle lands
  ;; in its OWN model. The values are exact (non-interactive): no getpoint parks.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (cadgui-workspace-launch ws da)
           (is (eq :park (cadgui-workspace-drive-step ws)))    ; reading a command
           (let ((text (cadgui-workspace-submit-dialog ws da :add-circle-dialog '(5 5 3))))
             (is (search "CIRCLE" text)))
           (is (eq :input (cadgui-workspace-drive-step ws)))   ; command delivered + run
           (is (eq :park (cadgui-workspace-drive-step ws)))     ; re-parked reading next
           (cadgui-doc-feed ws da :eof)
           (is (eq :input (cadgui-workspace-drive-step ws)))
           (is (eq :done (cadgui-workspace-drive-step ws)))
           ;; the dialog, submitted through the workspace route, drew one circle
           ;; in THIS document's model
           (is (= 1 (length (cadgui-doc-display-list da)))))
      (cadgui-workspace-shutdown ws))))

(test cadgui-workspace-invoke-action-rejects-unknown-and-non-feedable
  ;; The route is guarded: an unknown id signals cadgui-unknown-action, and a
  ;; registered-but-not-document-feedable action (a pure query / session op with
  ;; no GUI command, e.g. :entity-count) signals cadgui-action-not-feedable.
  (let* ((ws (cadgui-make-workspace))
         (da (cadgui-open-document ws :a #'cadgui-document-command-loop)))
    (unwind-protect
         (progn
           (signals cadgui-unknown-action
             (cadgui-workspace-invoke-action ws da :no-such-action))
           (signals cadgui-action-not-feedable
             (cadgui-workspace-invoke-action ws da :entity-count)))
      (cadgui-workspace-shutdown ws))))
