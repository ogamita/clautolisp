;;;; clautolisp/autolisp-debug-ui-dumb/tests/dumb-ui-tests.lisp

(in-package #:clautolisp.ui.dumb.tests)

(in-suite dumb-ui-suite)

(test continue-resumes-and-reports-hit
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob (clautolisp.debug:find-form-id-at-line (first metas) 3)
                                     :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      (is (contains output "Hit breakpoint"))
      (is (contains output "FROB"))
      (is (contains output "X = 7")))))     ; visible binding printed

(test source-listing-marks-current-line
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    ;; write the source file so lines-of can read it
    (with-open-file (out "frob.lsp" :direction :output :if-exists :supersede)
      (write-string +frob-source+ out))
    (unwind-protect
         (progn
           (clautolisp.debug:add-breakpoint
            ti frob (clautolisp.debug:find-form-id-at-line (first metas) 3) :when :before)
           (multiple-value-bind (result output)
               (run-ui (format nil "ls~%c~%") :context context :thread-info ti
                       :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                          (list (rt-sym "FROB") 7) context)))
             (declare (ignore result))
             (is (contains output ">>"))         ; current-line marker
             (is (contains output "(setq z (id x))"))))
      (ignore-errors (delete-file "frob.lsp")))))

(defparameter +two-source+
  ;; two compound statements so step-over has a next statement to land on:
  ;; 1: (defun id (a) a)
  ;; 2: (defun two (x / z)
  ;; 3:   (setq z (id x))    form 1 = setq, form 2 = (id x)
  ;; 4:   (id z))            form 3 = (id z)
  (format nil "(defun id (a) a)~%(defun two (x / z)~%  (setq z (id x))~%  (id z))"))

(test step-over-advances-statement
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    ;; break at the setq statement (form-id 1); 's' (step over the (id x)
    ;; call) then 'c'. Step over must land on the next statement (id z).
    (clautolisp.debug:add-breakpoint ti two 1 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "n~%c~%") :context context :thread-info ti
                :thunk (lambda ()
                         (clautolisp.autolisp-runtime:autolisp-eval
                          (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      ;; two stops shown: the breakpoint then the step
      (is (contains output "Hit breakpoint"))
      (is (contains output "Step")))))

(test eval-command-prints-variable
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob (clautolisp.debug:find-form-id-at-line (first metas) 3)
                                     :when :before)
    ;; 'e X' evaluates X in-frame (= 7), prints it, then continue
    (multiple-value-bind (result output)
        (run-ui (format nil "p X~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      (is (contains output (format nil "DBG> 7"))))))

(test eval-paren-form-prints-value
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob (clautolisp.debug:find-form-id-at-line (first metas) 3)
                                     :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "(setq x 99)~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      ;; (setq x 99) in-frame, then continue: frob returns z = (id x) = 99
      (is (eql 99 result))
      (is (contains output "99")))))

(test set-breakpoint-by-line-command
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    ;; break at TWO entry; 'B 4' sets a breakpoint at line 4 = (id z) (a
    ;; compound form with a poll point), then 'c' hits it, 'c' finishes.
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "b 4~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "breakpoint pp"))     ; confirmation of the set (pp number)
      (is (contains output "set at line 4"))
      ;; the by-line breakpoint actually fired: a hit reported at line 4
      (is (contains output "line 4")))))

(test abort-from-error-stop
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (load-and-instrument context "(defun boom () (nosuchfn 1))" "BOOM")
    ;; the stop auto-opens the sexp navigator (navigator=sexp, the default):
    ;; `q' at a stop asks for confirmation, `y' aborts (design-revision T4).
    (multiple-value-bind (result output)
        (run-ui (format nil "q~%y~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "BOOM")) context)))
      (is (eq :aborted result))
      (is (contains output "really abort?"))
      (is (contains output "Error")))))

(test stop-auto-opens-sexp-navigator
  ;; sedit-spec §7: with `set navigator sexp' (the default) each stop enters the
  ;; sexp form navigator directly, anchored on the current poll-point — no `nav'
  ;; command needed; the flat line window (ui-show-source) does not also print.
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (load-and-instrument context "(defun boom () (nosuchfn 1))" "BOOM")
    (multiple-value-bind (result output)
        (run-ui (format nil "q~%y~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "BOOM")) context)))
      (is (eq :aborted result))
      (is (contains output "NAV> "))                       ; entered NAV unprompted
      (is (contains output "【(NOSUCHFN 1)】")))))         ; anchored on the stop form

(test nav-aldo-prefix-routes-to-the-debugger
  ;; `aldo CMD' / `debug CMD' in NAV route CMD to the debugger interactor
  ;; explicitly (interactors design) — the same prefix EDIT uses; useful to
  ;; reach a debugger command NAV shadows (bare `b').
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (load-and-instrument context "(defun boom () (nosuchfn 1))" "BOOM")
    (multiple-value-bind (result output)
        (run-ui (format nil "aldo help~%q~%y~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "BOOM")) context)))
      (is (eq :aborted result))
      (is (contains output "DBG> commands:")))))           ; the debugger's help ran

(test return-value-from-error-stop
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (load-and-instrument context "(defun boom () (nosuchfn 1))" "BOOM")
    (multiple-value-bind (result output)
        (run-ui (format nil "r 42~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "BOOM")) context)))
      (declare (ignore output))
      (is (eql 42 result)))))

(test bare-r-prompts-for-the-return-value
  ;; the r expression is mandatory (AutoLISP functions always return
  ;; something): a bare `r' prompts for the value instead of returning nil
  ;; silently (error-while-debugging.issue).
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (load-and-instrument context "(defun boom () (nosuchfn 1))" "BOOM")
    (multiple-value-bind (result output)
        (run-ui (format nil "r~%42~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "BOOM")) context)))
      (is (contains output "return value? "))
      (is (eql 42 result)))))

(test step-at-an-error-stop-does-not-quit-the-debugger
  ;; `i' at an error stop used to DECLINE the stop (an unrecognised error
  ;; directive) and let the error unwind out of the debugger; now it refuses
  ;; with the §10.1 guidance and the loop keeps reading
  ;; (error-while-debugging.issue).
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (load-and-instrument context "(defun boom () (nosuchfn 1))" "BOOM")
    (multiple-value-bind (result output)
        (run-ui (format nil "i~%q~%y~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "BOOM")) context)))
      (is (contains output "can't step from an error stop"))
      (is (eq :aborted result)))))          ; still in the debugger; q aborted

(test a-failing-command-keeps-the-debugger-alive
  ;; an error escaping a command body is reported and the stop keeps reading —
  ;; a debugging state is only dropped by an explicit q/abort
  ;; (error-while-debugging.issue).
  (with-fresh-user-dictionary
    (let* ((context (fresh-context))
           (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
           (frob (fid-of (first metas)))
           (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
      (clautolisp.debug.ui:define-debugger-command (z zap) () "boom."
        (error "zap exploded"))
      (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
      (multiple-value-bind (result output)
          (run-ui (format nil "z~%c~%") :context context :thread-info ti
                  :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                     (list (rt-sym "FROB") 7) context)))
        ;; the framework's CALL-COMMAND reports it ("Error while executing the
        ;; command: zap exploded") and the stop keeps reading
        (is (contains output "hile executing"))
        (is (contains output "zap exploded"))
        (is (eql 7 result))))))              ; the stop survived; c continued

(test inspector-navigation-and-path
  (let* ((context (fresh-context))
         (metas (load-and-instrument context
                                     (format nil "(defun id (a) a)~%(defun frob (x / z)~%  (setq z (id x))~%  z)")
                                     "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.autolisp-runtime:set-variable
     (rt-sym "L") (first (clautolisp.autolisp-runtime:read-runtime-from-string "(10 20)")) context)
    (clautolisp.debug:add-breakpoint ti frob (clautolisp.debug:find-form-id-at-line (first metas) 3) :when :before)
    (multiple-value-bind (result output)
        ;; x L : inspect global L; d 0 : descend into car; p : path; q ; c
        (run-ui (format nil "v L~%d 0~%p~%q~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "INSPECT>"))
      (is (contains output "car"))
      (is (contains output "(CAR L)")))))      ; composed path expression

(test inspect-hook-opens-the-inspector-without-a-debugger
  "What CLAL-INSPECT calls: the inspector on the standard streams, no debugger
banner, back at q or at the end of the input."
  (is (functionp clautolisp.autolisp-runtime:*inspect-hook*))
  (flet ((inspect-with (input)
           (let ((output (make-string-output-stream))
                 (value (first (clautolisp.autolisp-runtime:read-runtime-from-string
                                "((10 20) \"abc\")"))))
             (let ((*standard-input* (make-string-input-stream input))
                   (*standard-output* output))
               (funcall clautolisp.autolisp-runtime:*inspect-hook* value))
             (get-output-stream-string output))))
    (let ((output (inspect-with (format nil "d 0~%p~%q~%"))))
      (is (contains output "INSPECT>"))
      (is (contains output "abc"))
      (is (contains output "(CAR "))
      (is (not (contains output "debugger attached"))))
    (is (contains (inspect-with "") "abc"))
    ;; a debugger command that resumes has nothing to resume here
    (is (contains (inspect-with (format nil "c~%q~%")) "abc"))))

(test help-and-unknown-command
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "h~%zzz~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "commands:"))
      (is (contains output "unknown command")))))

(test eof-on-input-continues
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    ;; empty input → EOF at the prompt → continue (CI/pipe safety, §18)
    (multiple-value-bind (result output)
        (run-ui "" :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore output))
      (is (eql 7 result)))))

;;; --- small helper --------------------------------------------------

(defun count-substring (string sub)
  (loop with len = (length sub)
        for start = 0 then (+ pos len)
        for pos = (search sub string :start2 start)
        while pos count 1))

(test dumb-ui-frame-and-list-commands
  ;; §0 vocabulary: lf (list frames), f/fi/fo/ft/fb (frame nav), ll/lp/lv
  (let* ((src (format nil "(defun id (a) a)~%(defun frob (x / z)~%  (setq z (id x))~%  (id x))"))
         (context (fresh-context))
         (metas (load-and-instrument context src "FROB" "ID"))
         (id-fid (fid-of (second metas)))   ; metas in name order: FROB, ID
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti id-fid 0 :when :before)  ; break at ID entry
    (multiple-value-bind (result output)
        (run-ui (format nil "lf~%fo~%lv~%fi~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "ID"))        ; lf lists the ID frame
      (is (contains output "FROB"))      ; ... and the caller FROB frame
      (is (contains output "frame")))))  ; fo/fi report the selected frame

(test dumb-ui-advance-command
  ;; §1 advance: from TWO entry, `a 4' runs to the poll point on line 4 (id z)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; break at TWO entry
    (multiple-value-bind (result output)
        (run-ui (format nil "a 4~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "line 4")))))   ; advanced to line 4

(test dumb-ui-delete-breakpoint
  ;; set a line-4 breakpoint, delete all, re-list (empty)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; break at TWO entry
    (multiple-value-bind (result output)
        (run-ui (format nil "b 4~%delete~%lb~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "deleted all breakpoints"))
      (is (contains output "no breakpoints")))))   ; lb after delete-all is empty

(test breakpoint-enable-disable-firing
  ;; engine: a disabled breakpoint stays in the table but does not fire (§2)
  (let* ((ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (bp (clautolisp.debug:add-breakpoint ti 5 2 :when :before)))
    (is (clautolisp.debug:find-active-breakpoint ti 5 2 :before))      ; fires
    (clautolisp.debug:set-breakpoint-enabled bp nil)
    (is (null (clautolisp.debug:find-active-breakpoint ti 5 2 :before))) ; disabled
    (clautolisp.debug:set-breakpoint-enabled bp t)
    (is (clautolisp.debug:find-active-breakpoint ti 5 2 :before))))    ; re-enabled

(test dumb-ui-disable-enable-commands
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; break at TWO entry
    (multiple-value-bind (result output)
        (run-ui (format nil "disable~%lb~%enable~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "disabled all breakpoints"))
      (is (contains output "(disabled)"))           ; lb shows the disabled state
      (is (contains output "enabled all breakpoints")))))

(test poll-point-id-registry
  ;; globally-stable poll-point ids: id <-> (fid, form-id) round-trips, stable,
  ;; unique across poll points (command reference §2 / DN-11)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (id-fid (fid-of (second metas)))
         (pp (clautolisp.debug:poll-point-id two 0)))
    (is (integerp pp))
    (is (equal (list two 0)
               (multiple-value-list (clautolisp.debug:poll-point-location pp))))
    (is (= pp (clautolisp.debug:poll-point-id two 0)))        ; stable
    (is (/= pp (clautolisp.debug:poll-point-id id-fid 0)))    ; unique per poll point
    (is (null (clautolisp.debug:poll-point-location 999999)))))  ; unknown id → NIL

(test dumb-ui-break-by-pp-and-list-shows-pp
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (pp (clautolisp.debug:poll-point-id
              two (clautolisp.debug:find-form-id-at-line (first metas) 4))))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        (run-ui (format nil "b pp~D~%lb~%c~%" pp) :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore result))
      (is (contains output (format nil "breakpoint pp~D set" pp)))  ; break ppN
      (is (contains output (format nil "pp~D" pp))))))              ; lb shows pp

(test dumb-ui-condition-and-ignore
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (pp (clautolisp.debug:poll-point-id
              two (clautolisp.debug:find-form-id-at-line (first metas) 4))))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        ;; set a line-4 bp, attach a condition, then an ignore count, then run
        (run-ui (format nil "b 4~%condition ~D (id 1)~%ignore ~D 2~%c~%" pp pp)
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore result))
      (is (contains output (format nil "breakpoint pp~D condition set" pp)))
      (is (contains output (format nil "breakpoint pp~D will ignore the next 2 hit" pp))))))

(test dumb-ui-list-polls-numbers-poll-points
  ;; `list polls' lists the current function's poll points with their numbers,
  ;; lines, and breakpoint status (TUI Numbered Poll-Points)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (pp4 (clautolisp.debug:poll-point-id
               two (clautolisp.debug:find-form-id-at-line (first metas) 4))))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        (run-ui (format nil "b 4~%list polls~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore result))
      (is (contains output (format nil "pp~D  line 4" pp4)))  ; pp number + line
      (is (contains output "*breakpoint")))))                 ; the line-4 bp marked

(test dumb-ui-nav-sub-mode
  ;; `nav' opens a structural-navigation sub-mode over the current function's
  ;; reconstructed (defun …) form; d/>/q move and leave
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint
     ti frob (clautolisp.debug:find-form-id-at-line (first metas) 3) :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%d~%>~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      (is (contains output "NAV"))          ; entered the nav sub-mode
      (is (contains output "DEFUN"))        ; reconstructed source form shown
      (is (contains output "【")))))         ; selection bracket

(test dumb-ui-nav-enters-at-first-poll-point
  ;; bug-aldo-nav-entry-and-breakpoint-flow §1: entering the form navigator
  ;; selects the FIRST poll-point (the first body form), not the whole defun.
  ;; FROB's first body form is (setq z (id x)) on line 3.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      ;; The in-memory test source has no file on disk, so the navigator renders
      ;; the reconstructed form with prin1 (upper-cased). The selection bracket
      ;; wraps the first body form (SETQ …), never the whole DEFUN.
      (is (contains output "【(SETQ"))          ; selection is the first body form
      (is (not (contains output "【(DEFUN")))))) ; not the whole toplevel form

(test dumb-ui-nav-reaches-debugger-commands
  ;; bug-aldo-nav-command-dictionary: in NAV the navigator dictionary is stacked
  ;; over the global debugger dictionary — non-motion tokens dispatch as debugger
  ;; commands. `lb' lists breakpoints from NAV (staying in NAV), and `c'
  ;; (continue) resumes execution straight from NAV.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%lb~%p x~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))                     ; `c' from NAV resumed and finished
      (is (contains output "pp"))             ; `lb' listed a breakpoint by pp
      (is (contains output "7")))))           ; `p x' printed the parameter

(test dumb-ui-nav-edit-word-bridges-into-sedit
  ;; spec §7: the `edit' word (and insert/wrap/…) in NAV enters the sedit
  ;; structural editor. Here the test source has no on-disk file, so the bridge
  ;; reports it can't fetch the source — which confirms the word reached the
  ;; bridge (not the debugger fall-through), then `c' resumes.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%edit~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))                           ; `c' resumed after the bridge
      (is (contains output "no source text")))))    ; `edit' reached nav-edit-session

(test nav-edit-spans-a-bare-atom-tail
  ;; nav-edit-span-atom-tail.issue: FROB's last body form is the bare atom
  ;; `z' (interned symbols carry no per-occurrence position), so the span
  ;; used to stop at line 3 and `edit' fed sedit "(defun frob (x / z)\n
  ;; (setq z (id x))" — an unterminated list. The paren-balancing end scan
  ;; now recovers the true extent; `edit' must reach SEDIT>.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (with-open-file (out "frob.lsp" :direction :output :if-exists :supersede)
      (write-string +frob-source+ out))
    (unwind-protect
         (progn
           (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
           (multiple-value-bind (result output)
               (run-ui (format nil "edit~%aldo c~%")
                       :context context :thread-info ti
                       :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                          (list (rt-sym "FROB") 7) context)))
             (is (eql 7 result))
             (is (contains output "SEDIT> "))
             (is (not (contains output "unterminated")))))
      (ignore-errors (delete-file "frob.lsp")))))

(test nav-edit-enters-the-sedit-interactor
  ;; design-revision T2 Option A: the editing words enter ONE SEDIT
  ;; interactor (prompt SEDIT>, no internal NAV/EDIT modes) stacked over the
  ;; navigator and the stop; its `q' above the debugger asks before aborting
  ;; (T4), and `aldo c' from inside resumes — the directive cascades out.
  ;; (the function's last body form is a LIST: a bare-atom tail trips the
  ;; span bug filed as issues/closed/nav-edit-span-atom-tail.issue)
  (let* ((context (fresh-context))
         (source (format nil "(defun id (a) a)~%(defun grob (x)~%  (id (id x)))"))
         (metas (load-and-instrument context source "GROB" "ID"))
         (grob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (with-open-file (out "frob.lsp" :direction :output :if-exists :supersede)
      (write-string source out))
    (unwind-protect
         (progn
           (clautolisp.debug:add-breakpoint ti grob 0 :when :before)
           (multiple-value-bind (result output)
               (run-ui (format nil "edit~%q~%n~%aldo c~%")
                       :context context :thread-info ti
                       :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                          (list (rt-sym "GROB") 7) context)))
             (is (eql 7 result))                     ; `aldo c' resumed from SEDIT
             (is (contains output "SEDIT> "))        ; one SEDIT interactor
             (is (contains output "really abort?")))) ; q above a stop asks (T4)
      (ignore-errors (delete-file "frob.lsp")))))

(test dumb-ui-nav-evaluates-a-lisp-form-at-the-prompt
  ;; a (form) typed in NAV evaluates in the current frame and prints, like the REPL
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        ;; `quote' needs no builtins in the bare test runtime
        (run-ui (format nil "nav~%(quote 99)~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      (is (contains output "99")))))                ; the form was evaluated

(test dumb-ui-nav-e-evaluates-the-selection
  ;; navi-sedit-eval-command: `e' evaluates the SELECTED form in the stopped
  ;; frame and prints NAV> value; `e FORM' evaluates FORM; an error is
  ;; reported and the navigator stays (the later `c' still resumes)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        ;; the selection starts on (SETQ Z (ID X)); d > > selects (ID X)
        (run-ui (format nil "nav~%d~%>~%>~%e~%e (quote 5)~%e (srt-no-such-fn 1)~%c~%")
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      (is (contains output "【(ID X)】"))
      (is (contains output (format nil "NAV> 7~%")))    ; (ID X) with X = 7
      (is (contains output (format nil "NAV> 5~%")))
      (is (contains output "NAV> eval error:")))))

(test dumb-ui-nav-pretty-prints-a-sourceless-form
  ;; a navigated form with no source file (in-memory source) is laid out by the
  ;; AutoLISP indentation rules with the selection marked — not one flat line
  (let* ((context (fresh-context))
         (source (format nil "(defun id (a) a)~%(defun lng (x)~%  (setq aaaaaaaaaaaa (id x))~%  (setq bbbbbbbbbbbb (id x))~%  (id x))"))
         (metas (load-and-instrument context source "LNG" "ID"))
         (lng (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti lng 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "q~%y~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "LNG") 7) context)))
      (declare (ignore result))
      ;; header line + 2-space-indented body lines, the first poll-point marked
      (is (contains output (format nil "(DEFUN LNG (X)~%")))
      (is (contains output (format nil "~%  【(SETQ AAAAAAAAAAAA (ID X))】~%")))
      (is (contains output (format nil "~%  (SETQ BBBBBBBBBBBB (ID X))~%"))))))

(test dumb-ui-nav-no-redisplay-after-an-output-command
  ;; an output-only turn (a stacked debugger command like `lb') must not repeat
  ;; the whole navigator view (the duplicate display); a bare RET redisplays
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        ;; the stop auto-opens NAV (renders once); `lb' outputs without
        ;; re-rendering; the empty line forces one redisplay; `c' resumes
        (run-ui (format nil "lb~%~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      (is (= 2 (loop with start = 0 with n = 0
                     for pos = (search "(DEFUN FROB" output :start2 start)
                     while pos do (incf n) (setf start (1+ pos))
                     finally (return n)))))))

(test dumb-ui-settings-unknown-name-is-reported
  ;; asking for a setting that doesn't exist reports it (does not print a value)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil ",settings list~%,settings navigator~%c~%") :context context
                :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "unknown setting"))       ; `list' is not a setting
      (is (contains output "navigator = sexp")))))   ; a real one still works

(test dumb-ui-run-command-runs-a-debugger-command-outside-a-stop
  ;; spec §7: ui-run-command drives a debugger command with no current stop, so
  ;; clal-sedit's debug/aldo prefix (via *debug-command-hook*) can reach `help'.
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (output (make-string-output-stream))
         (ui (clautolisp.ui.dumb:make-dumb-ui :input (make-string-input-stream "")
                                              :output output))
         (session (clautolisp.debug.ui:start-session :ui ui :thread-info ti :context context)))
    (clautolisp.debug.ui:ui-run-command ui session "help")
    (is (contains (get-output-stream-string output) "continue"))))

(test dumb-ui-nav-help-lists-debugger-commands
  ;; bug-aldo-nav-command-dictionary: `?' in NAV derives from the union of the
  ;; active dictionaries — the motion keys AND the debugger commands.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%?~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "motion:"))          ; the navigator motion keys
      (is (contains output "continue")))))       ; and the debugger vocabulary

(test dumb-ui-nav-breakpoint-idempotent
  ;; bug-aldo-duplicate-breakpoint: `b' twice on the same selected poll-point
  ;; keeps one breakpoint and one decoration; the second reports "already set".
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%b~%b~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      ;; The first `b' sets it; the second reports "already set" — printed only
      ;; when cmd-set-breakpoint found the existing breakpoint and created no
      ;; duplicate (the engine-level count invariant is checked by
      ;; IDEMPOTENT-BREAKPOINT-KEEPS-ONE-PER-POLL-POINT; breakpoints here are
      ;; cleared on session teardown so a post-run count is unusable).
      (is (contains output "set on the selected form"))          ; first `b'
      (is (contains output "already set on the selected form"))))) ; second `b'

(test dumb-ui-open-navigation-request-browses-without-a-stop
  ;; bug-aldo-nav-entry-and-breakpoint-flow §2: ui-open-navigation-request opens
  ;; the navigator on a function with NO stop — the (clal-nav-function 'NAME)
  ;; pre-debug entry the REPL drives after a turn, resolving NAME in the session
  ;; context (no fake break, no synthetic toplevel poll-point).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (output (make-string-output-stream))
         (input (make-string-input-stream (format nil "q~%")))
         (ui (clautolisp.ui.dumb:make-dumb-ui :input input :output output))
         (session (clautolisp.debug.ui:start-session
                   :ui ui :thread-info ti :context context)))
    (declare (ignore metas))
    (let ((clautolisp.autolisp-runtime.internal:*active-evaluation-context* context))
      (clautolisp.debug.ui:ui-open-navigation-request ui session '(:function "FROB")))
    (let ((out (get-output-stream-string output)))
      (is (contains out "FROB"))              ; browsed to FROB's source
      (is (contains out "NAV"))               ; opened the navigator
      (is (not (contains out "Hit breakpoint")))))) ; no fake break was staged

(test dumb-ui-break-once
  ;; `break once' / `bo' set a volatile breakpoint (removed on first hit)
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        (run-ui (format nil "break once 4~%lb~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "(once)"))            ; lb shows it is volatile
      (is (contains output "set at line 4")))))

(test dumb-ui-apropos
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "apropos frame~%apropos nosuchword~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "list frames"))           ; matched line(s)
      (is (contains output "no command matching")))))  ; the miss

(test dumb-ui-bpcmd-runs-then-stops
  ;; `bpcmd ppN FORM' evaluates FORM when the breakpoint hits, shows it, and
  ;; then STOPS as usual (command reference §2). Distinct from `trace'.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (pp4 (clautolisp.debug:poll-point-id
               two (clautolisp.debug:find-form-id-at-line (first metas) 4))))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        ;; bp at line 4, attach a command, continue (hits 4 → prints → stops), continue
        (run-ui (format nil "b 4~%bpcmd ~D (id 1)~%lb~%c~%c~%" pp4)
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output (format nil "breakpoint pp~D command set" pp4)))
      (is (contains output "(bpcmd)"))                        ; lb annotation
      (is (contains output (format nil "pp~D: 1" pp4))))))     ; FORM ran, then stopped

(test dumb-ui-trace-then-continues
  ;; `trace FN' prints a trace line each time FN is entered and continues
  ;; transparently (command reference §6.4): TWO calls ID twice.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        (run-ui (format nil "trace ID~%lb~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))                              ; ran to completion (no stop at ID)
      (is (contains output "tracing ID"))
      (is (contains output "(traced)"))                ; lb annotation
      (is (contains output "TRACE> ID")))))            ; the trace line fired

(test dumb-ui-rbreak-sets-breakpoints-by-wildcard
  ;; `rbreak PATTERN' sets an entry breakpoint on every instrumented function
  ;; whose name matches the wcmatch wildcard (command reference §2).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (id  (fid-of (second metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at TWO entry
    (multiple-value-bind (result output)
        ;; match only ID (not TWO); lb should then show an entry bp on ID's fid.
        ;; ID is entered twice, so two further continues follow.
        (run-ui (format nil "rbreak ID~%lb~%c~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "rbreak: 1 breakpoint set: ID"))
      (is (contains output (format nil "fid ~D form 0" id))))))  ; bp landed on ID entry

(test dumb-ui-catch-toggles-error-policy
  ;; `catch error|caught on|off' toggles what stops execution and reports the
  ;; policy (command reference §2).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "catch caught on~%catch error off~%catch~%c~%")
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (is (eql 7 result))
      ;; the final bare `catch' reports the toggled policy
      (is (contains output "error off"))
      (is (contains output "caught on")))))

(test dumb-ui-command-table-dispatch
  ;; a user command registered via define-debugger-command dispatches through
  ;; the command table in the dumb UI, receives its parsed arg, and reaches the
  ;; session via the *debugger-ui* dynamic var (command reference §8).
  (with-fresh-user-dictionary
    (let* ((context (fresh-context))
           (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
           (frob (fid-of (first metas)))
           (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
      (clautolisp.debug.ui:define-debugger-command (z zap) (n) "zap N."
        (clautolisp.ui.dumb::out clautolisp.debug.ui:*debugger-ui* "ZAPPED ~A~%" n)
        nil)
      (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
      (multiple-value-bind (result output)
          (run-ui (format nil "zap 42~%c~%") :context context :thread-info ti
                  :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                     (list (rt-sym "FROB") 7) context)))
        (is (eql 7 result))                  ; user cmd returned nil → kept reading → c resumed
        (is (contains output "ZAPPED 42")))))) ; dispatched + parsed arg + reached the UI

(test dumb-ui-autolisp-defined-command
  ;; an AutoLISP function registered as a command (the AutoLISP-side
  ;; define-debugger-command, command reference §8) dispatches in the dumb UI,
  ;; receives its parsed arg as an AutoLISP string, and runs in the stop context.
  (with-fresh-user-dictionary
    (let* ((context (fresh-context))
           (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
           (frob (fid-of (first metas)))
           (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
           ;; the command body: (lambda (n) (setq zz n)) — records its arg in ZZ
           (fnval (clautolisp.autolisp-runtime:autolisp-eval
                   (first (clautolisp.autolisp-runtime:read-runtime-from-string
                           "(lambda (n) (setq zz n))"))
                   context)))
      (clautolisp.debug.ui::register-autolisp-command '("z" "zap") fnval nil)
      (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
      (multiple-value-bind (result output)
          (run-ui (format nil "zap hello~%c~%") :context context :thread-info ti
                  :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                     (list (rt-sym "FROB") 7) context)))
        (declare (ignore output))
        (is (eql 7 result))
        ;; the AutoLISP command body set ZZ to the passed arg "hello"
        (is (string= "hello"
                     (clautolisp.autolisp-runtime:autolisp-string-value
                      (nth-value 0 (clautolisp.autolisp-runtime:lookup-variable
                                    (rt-sym "ZZ") context)))))))))

(test dumb-ui-escape-word-reaches-builtin
  ;; the `debugger' escape word forces the built-in meaning of a token a user
  ;; command shadows (command reference §8).
  (with-fresh-user-dictionary
    (let* ((context (fresh-context))
           (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
           (frob (fid-of (first metas)))
           (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
      (clautolisp.debug.ui:define-debugger-command (c continue) () "shadow c."
        (clautolisp.ui.dumb::out clautolisp.debug.ui:*debugger-ui* "USER-C~%")
        nil)
      (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
      (multiple-value-bind (result output)
          (run-ui (format nil "c~%debugger c~%") :context context :thread-info ti
                  :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                     (list (rt-sym "FROB") 7) context)))
        (is (eql 7 result))                  ; `debugger c' reached the built-in continue
        (is (contains output "USER-C"))))))  ; plain `c' ran the shadowing user command

(test dumb-ui-command-word-reaches-builtin
  ;; the systematic form of the escape: the interactor framework's `command'
  ;; word (like bash's `command') skips the user dictionaries — `command c'
  ;; reaches the built-in continue a user command shadows.
  (with-fresh-user-dictionary
    (let* ((context (fresh-context))
           (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
           (frob (fid-of (first metas)))
           (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
      (clautolisp.debug.ui:define-debugger-command (c continue) () "shadow c."
        (clautolisp.ui.dumb::out clautolisp.debug.ui:*debugger-ui* "USER-C~%")
        nil)
      (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
      (multiple-value-bind (result output)
          (run-ui (format nil "c~%command c~%") :context context :thread-info ti
                  :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                     (list (rt-sym "FROB") 7) context)))
        (is (eql 7 result))                  ; `command c' reached the built-in continue
        (is (contains output "USER-C"))))))  ; plain `c' ran the shadowing user command

(test a-command-on-the-ambient-bottom-interactor-is-reachable-at-a-stop
  ;; interactor-design-revision.issue D3/D6: the stop's ALDO stacks OVER the
  ;; ambient stack (the REPL's AUTOLISP bottom interactor), so a user
  ;; command registered on the bottom interactor — the "global" user
  ;; command — dispatches from DBG>, and `NAME CMD' routes to it.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (bottom (clautolisp.interactor:make-interactor :name "BOTTOM" :alias "lisp")))
    (clautolisp.interactor:bind-command
     (clautolisp.interactor:interactor-user-commands bottom)
     '(gg) '() "gg." (lambda () (format t "GG-RAN~%") nil))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (let ((clautolisp.interactor:*interactor-stack*
            (list (clautolisp.interactor:make-activation bottom))))
      (multiple-value-bind (result output)
          (run-ui (format nil "gg~%lisp gg~%c~%") :context context :thread-info ti
                  :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                     (list (rt-sym "FROB") 7) context)))
        (is (eql 7 result))
        ;; bare fall-through AND alias routing both reached the bottom command
        (is (eql 2 (count-substring output "GG-RAN")))))))

(test dumb-ui-clal-break-enters-debugger
  ;; The programmatic entry INVOKE-DEBUGGER-BREAK (what the CLAL-BREAK /
  ;; CLAL-INVOKE-DEBUGGER builtins call via *debug-break-hook*) drops into the
  ;; debugger at the current poll point with a message; `c' resumes (command
  ;; reference §1). Driven directly here since the bare test runtime does not
  ;; install the core builtins.
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (multiple-value-bind (result output)
        (run-ui (format nil "c~%") :context context :thread-info ti
                :thunk (lambda ()
                         (clautolisp.debug:invoke-debugger-break "halt here")
                         5))
      (is (eql 5 result))                 ; resumed and finished
      (is (contains output "Break"))      ; the programmatic stop was shown
      (is (contains output "halt here"))))) ; with the message

(test clal-break-hook-installed
  ;; the debug system installs the programmatic-break hook the builtins call.
  (is (eq #'clautolisp.debug:invoke-debugger-break
          clautolisp.autolisp-runtime:*debug-break-hook*)))

(test dumb-ui-nav-line-mode
  ;; the `navigator line' setting makes `nav' walk poll-point lines flatly
  ;; instead of the sexp tree (command reference §8); d advances to the next.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (clautolisp.debug.ui:*aldo-configuration*
           (let ((c (copy-tree clautolisp.debug.ui:*default-aldo-configuration*)))
             (setf (cdr (assoc :navigator c)) :line)
             c)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "nav~%d~%q~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "NAV(line"))       ; entered line mode
      (is (contains output "line 3"))         ; first poll-point line
      (is (contains output "line 4")))))      ; d advanced to the next

(test dumb-ui-value-line-width-setting-applied
  ;; the `value-line-width' setting governs single-line value previews
  ;; (command reference §8); set it small and a long value is truncated.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +frob-source+ "FROB" "ID"))
         (frob (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (clautolisp.debug.ui:*aldo-configuration*
           (copy-tree clautolisp.debug.ui:*default-aldo-configuration*)))
    (clautolisp.debug:add-breakpoint ti frob 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "set value-line-width 8~%p \"abcdefghijklmnopqrstuvwxyz\"~%c~%")
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "FROB") 7) context)))
      (declare (ignore result))
      (is (contains output "…")))))            ; truncated at the configured width

(test dumb-ui-break-on-caught-setting-applied
  ;; the `break-on-caught' setting takes effect at session start: it seeds
  ;; *break-on-caught-error* (command reference §8).
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (captured :unset)
         (clautolisp.debug.ui:*aldo-configuration*
           (let ((c (copy-tree clautolisp.debug.ui:*default-aldo-configuration*)))
             (setf (cdr (assoc :break-on-caught c)) t)
             c)))
    (run-ui "" :context context :thread-info ti
            :thunk (lambda () (setf captured clautolisp.debug:*break-on-caught-error*)))
    (is (eq t captured))))

(test dumb-ui-return-at-normal-stop-supplies-value
  ;; `return VALUE' at a NORMAL (non-error) breakpoint stop makes the innermost
  ;; instrumented form return VALUE (command reference §1 return / spec §10.1).
  ;; Regression: apply-resume-directive used to drop :continue-with-return at a
  ;; normal stop. Break at TWO's entry, return 99 → TWO yields 99 (not 7).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; entry stop
    (multiple-value-bind (result output)
        (run-ui (format nil "r 99~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore output))
      (is (eql 99 result)))))           ; the returned value replaced the body

(test dumb-ui-browse-goto-definition-history-back
  ;; the source-browse stack (command reference §3): goto/definition push a
  ;; (name . position), history lists it, back pops — none of which touch
  ;; execution (TWO still returns 7).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "goto ID~%definition TWO~%history~%back~%goto NOPE~%c~%")
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))                                  ; browsing did not move execution
      (is (contains output "ID:"))                         ; goto displayed ID
      (is (contains output "TWO:"))                        ; definition displayed TWO
      (is (contains output "0: TWO"))                      ; history, innermost first
      (is (contains output "back to ID"))                  ; back popped to ID
      (is (contains output "no function named NOPE")))))

(test dumb-ui-break-line-dot-k-and-line-col
  ;; `b LINE.K' and `b LINE:COL' designate a specific poll point on a line
  ;; (command reference §2). Line 3 of +two-source+ holds several poll points.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (meta (first metas))
         (two (fid-of meta))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (ids (clautolisp.debug:form-ids-at-line meta 3))
         (col (clautolisp.source:source-position-start-column
               (clautolisp.debug:form-id-position meta (first ids)))))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry to issue commands
    (multiple-value-bind (result output)
        (run-ui (format nil "b 3.1~%b 3.2~%b 3:~D~%lb~%c~%c~%c~%c~%" col)
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore result))
      (is (>= (length ids) 2))                       ; line 3 indeed has ≥2 poll points
      (is (contains output "set at 3.1"))            ; the K-th poll-point form
      (is (contains output "set at 3.2"))
      (is (contains output (format nil "set at 3:~D" col))))))  ; the LINE:COL form

(test dumb-ui-navigation-history-restore
  ;; the cross-stop navigation history: a browse state is saved on each
  ;; debugger re-entry and `restore N' returns to it (command reference §3).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (meta (first metas))
         (two (fid-of meta))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    ;; two stops: line 3 then line 4
    (clautolisp.debug:add-breakpoint ti two (clautolisp.debug:find-form-id-at-line meta 3) :when :before)
    (clautolisp.debug:add-breakpoint ti two (clautolisp.debug:find-form-id-at-line meta 4) :when :before)
    (multiple-value-bind (result output)
        ;; stop 1: browse to ID, continue; stop 2: history shows the saved state,
        ;; restore 0 returns to it.
        (run-ui (format nil "goto ID~%c~%history~%restore 0~%c~%")
                :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore result))
      (is (contains output "saved navigation states"))  ; the browse state was saved on re-entry
      (is (contains output "restored to ID")))))         ; restore 0 returned to it

(test dumb-ui-search-lists-matching-functions
  ;; `search PATTERN' lists instrumented functions whose name matches the
  ;; wildcard (command reference §3, name search v1).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "search *~%search z*~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (declare (ignore result))
      (is (contains output "ID"))                          ; * matches both
      (is (contains output "TWO"))
      (is (contains output "no function name matches z*")))))  ; the miss

(test dumb-ui-jump-skips-intervening-forms
  ;; `jump 4' from the setq (line 3) resumes at (id z) (line 4) WITHOUT running
  ;; the setq, so z is never assigned and TWO returns nil instead of 7 — the
  ;; defining property of jump vs advance (command reference §1).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (setq-form (clautolisp.debug:find-form-id-at-line (first metas) 3)))
    (clautolisp.debug:add-breakpoint ti two setq-form :when :before)  ; stop at the setq
    (multiple-value-bind (result output)
        (run-ui (format nil "jump 4~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (contains output "jumping to"))
      (is (not (eql 7 result))))))    ; the setq was skipped (would have given 7)

(test dumb-ui-jump-backward-rejected
  ;; v1 supports forward jumps only; a backward target is rejected and execution
  ;; is unaffected (TWO still returns 7).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (idz-form (clautolisp.debug:find-form-id-at-line (first metas) 4)))
    (clautolisp.debug:add-breakpoint ti two idz-form :when :before)  ; stop at (id z), z already set
    (multiple-value-bind (result output)
        (run-ui (format nil "jump 3~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "backward jump not supported")))))

(test dumb-ui-watch-stops-on-change
  ;; `watch VAR' stops when the variable's value changes (a software
  ;; watchpoint; command reference §2). In TWO, z goes nil → 7 via the setq.
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)  ; stop at entry
    (multiple-value-bind (result output)
        (run-ui (format nil "watch z~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "watching"))
      (is (contains output "Watchpoint"))
      (is (contains output "changed"))
      (is (contains output "7")))))               ; the new value reported

(test dumb-ui-watch-predicate-edge
  ;; `watch VAR FORM' stops when FORM first becomes true. `watch z z' stops the
  ;; moment z becomes non-nil (no arithmetic builtin needed).
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "watch z z~%c~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "when"))                ; reported as a predicated watch
      (is (contains output "Watchpoint")))))

(test dumb-ui-unwatch-removes-watch
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "watch z~%unwatch z~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "unwatched z"))
      (is (not (contains output "Watchpoint"))))))  ; watch gone, never fired

(test dumb-ui-untrace-removes-tracepoint
  (let* ((context (fresh-context))
         (metas (load-and-instrument context +two-source+ "TWO" "ID"))
         (two (fid-of (first metas)))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t)))
    (clautolisp.debug:add-breakpoint ti two 0 :when :before)
    (multiple-value-bind (result output)
        (run-ui (format nil "trace ID~%untrace ID~%c~%") :context context :thread-info ti
                :thunk (lambda () (clautolisp.autolisp-runtime:autolisp-eval
                                   (list (rt-sym "TWO") 7) context)))
      (is (eql 7 result))
      (is (contains output "untraced ID"))
      (is (not (contains output "TRACE> ID"))))))      ; tracepoint gone, never fired

;;; --- pre-debug file/directory navigation (aldo-pre-debug.issue) ---

(test nav-window-bounds-clamps-and-defaults
  (multiple-value-bind (lo hi) (clautolisp.ui.dumb::nav-window-bounds 5 20 0)
    (is (= 0 lo)) (is (= 20 hi)))          ; window 0 -> whole range
  (multiple-value-bind (lo hi) (clautolisp.ui.dumb::nav-window-bounds 5 20 2)
    (is (= 3 lo)) (is (= 8 hi)))           ; +-2 around index 5
  (multiple-value-bind (lo hi) (clautolisp.ui.dumb::nav-window-bounds 0 20 2)
    (is (= 0 lo)) (is (= 3 hi))))          ; clamped at the low end

(test nav-lsp-file-p-recognizes-lsp-case-insensitively
  (is (clautolisp.ui.dumb::nav-lsp-file-p #p"/x/foo.lsp"))
  (is (clautolisp.ui.dumb::nav-lsp-file-p #p"/x/FOO.LSP"))
  (is (not (clautolisp.ui.dumb::nav-lsp-file-p #p"/x/foo.txt"))))

(test nav-directory-entries-and-initial-index
  ;; A per-process name: a fixed one, left by another user's run, would be
  ;; unwritable here (the sticky /tmp). The state is seeded per process --
  ;; every SBCL image starts with the same default *RANDOM-STATE*.
  (let ((base (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "clal-navdir-test-~36R"
                                        (random (expt 36 8) (make-random-state t)))
                                (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (ensure-directories-exist (merge-pathnames "sub/keep" base))
           (dolist (name '("alpha.lsp" "beta.lsp" "notes.txt"))
             (with-open-file (s (merge-pathnames name base)
                                :direction :output :if-exists :supersede
                                :if-does-not-exist :create)
               (write-string "(defun z ())" s)))
           (let* ((entries (clautolisp.ui.dumb::nav-read-dir-entries base))
                  (names (map 'list (lambda (e) (getf e :name)) entries)))
             (is (string= "../" (getf (aref entries 0) :name)))   ; .. first
             (is (member "alpha.lsp" names :test #'string=))
             (is (member "beta.lsp" names :test #'string=))
             (is (member "notes.txt" names :test #'string=))
             (is (member "sub/" names :test #'string=))
             ;; initial selection defaults to the first .lsp file
             (let ((idx (clautolisp.ui.dumb::nav-initial-dir-index entries nil)))
               (is (string= "alpha.lsp" (getf (aref entries idx) :name))))
             ;; a select-name overrides the default
             (let ((idx (clautolisp.ui.dumb::nav-initial-dir-index entries "beta.lsp")))
               (is (string= "beta.lsp" (getf (aref entries idx) :name))))))
      (ignore-errors (uiop:delete-directory-tree base :validate t)))))

(test nav-file-form-index-for-line
  (let ((path (uiop:tmpize-pathname (merge-pathnames "clal-navfile-test.lsp" (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (s path :direction :output :if-exists :supersede
                                   :if-does-not-exist :create)
             ;; line 1-2: (defun a ...)   line 4-5: (defun b ...)
             (write-string (format nil "(defun a (x)~%  x)~%~%(defun b (y)~%  y)~%") s))
           (let ((forms (clautolisp.ui.dumb::nav-read-file-forms
                         (namestring (truename path)))))
             (is (= 2 (length forms)))
             (is (= 0 (clautolisp.ui.dumb::nav-form-index-for-line forms nil)))  ; nil -> first
             (is (= 0 (clautolisp.ui.dumb::nav-form-index-for-line forms 1)))    ; line 1 -> first
             (is (= 1 (clautolisp.ui.dumb::nav-form-index-for-line forms 4)))))  ; line 4 -> second
      (ignore-errors (delete-file path)))))

(test nav-motion-keys-are-canonical-and-collision-free
  ;; The letter aliases i/k/jj/j/l/ll were retired: they shadowed debugger verbs
  ;; (i into, j jump, ll list-locals), which NAV must now reach directly through
  ;; the stacked dictionary (bug-aldo-nav-command-dictionary). Only the sedit
  ;; spec §5 motion keys (d u > < << >> ±N q) are navigator keys — now real
  ;; commands of the NAVI dictionary (interactor-unification).
  (flet ((k (c) (clautolisp.debug.ui:find-command
                 clautolisp.ui.dumb::*navi-commands* c)))
    (is (not (null (k "u"))))
    (is (not (null (k "d"))))
    (is (not (null (k "<"))))
    (is (not (null (k ">"))))
    (is (not (null (k "<<"))))
    (is (not (null (k ">>"))))
    (is (not (null (k "q"))))
    (is (not (null (k "quit"))))
    (is (not (null (k "skip"))))                    ; ±N reads as the skip motion
    ;; the retired letter aliases are no longer navigator keys — they fall
    ;; through to the debugger dictionary
    (is (null (k "i")))  (is (null (k "j")))  (is (null (k "ll")))
    (is (null (k "k")))  (is (null (k "l")))  (is (null (k "jj")))
    (is (null (k "z")))))

(test nav-make-file-loc-is-a-file-location-selecting-line
  (let ((path (uiop:tmpize-pathname (merge-pathnames "clal-navfileloc-test.lsp" (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (s path :direction :output :if-exists :supersede
                                   :if-does-not-exist :create)
             (write-string (format nil "(defun a (x)~%  x)~%~%(defun b (y)~%  y)~%") s))
           (let ((loc (clautolisp.ui.dumb::nav-make-file-loc (namestring (truename path)) 4)))
             (is (eq :file (clautolisp.ui.dumb::nav-loc-kind loc)))
             (is (= 2 (length (clautolisp.ui.dumb::nav-loc-file-forms loc))))
             (is (= 1 (clautolisp.ui.dumb::nav-loc-file-index loc)))))   ; line 4 -> 2nd form
      (ignore-errors (delete-file path)))))

(test nav-make-file-loc-empty-file-selects-nil
  (let ((path (uiop:tmpize-pathname (merge-pathnames "clal-navempty-test.lsp" (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (s path :direction :output :if-exists :supersede
                                   :if-does-not-exist :create))
           (let ((loc (clautolisp.ui.dumb::nav-make-file-loc (namestring (truename path)))))
             (is (eq :file (clautolisp.ui.dumb::nav-loc-kind loc)))
             (is (= 0 (length (clautolisp.ui.dumb::nav-loc-file-forms loc))))))
      (ignore-errors (delete-file path)))))

;;; --- inline decoration weaving (aldo-pre-debug.issue) ---

(test nav-form-end-scans-matching-close
  (let ((lines (coerce (list "(defun demo (a)"
                             "  (if a"
                             "      1"
                             "      2))")
                       'simple-vector)))
    ;; whole defun: starts 1:1, closes at 4:9 (the second ')')
    (multiple-value-bind (l c) (clautolisp.ui.dumb::%nav-form-end lines 1 1)
      (is (= 4 l)) (is (= 9 c)))
    ;; the if: starts 2:3, closes at 4:8 (the first ')')
    (multiple-value-bind (l c) (clautolisp.ui.dumb::%nav-form-end lines 2 3)
      (is (= 4 l)) (is (= 8 c)))))

(test nav-form-end-ignores-parens-in-strings
  (let ((lines (coerce (list "(foo \")))\" bar)") 'simple-vector)))
    ;; the )))" inside the string must not close the form; it closes at 1:15
    (multiple-value-bind (l c) (clautolisp.ui.dumb::%nav-form-end lines 1 1)
      (is (= 1 l)) (is (= 15 c)))))

(test nav-weave-line-consumes-leading-space
  ;; selection 【 before col 3 (a leading space is consumed), 】 after col 10
  (is (string= " 【(setq x)】"
               (clautolisp.ui.dumb::%nav-weave-line "  (setq x)" 0
                                                    '((3 . "【")) '((11 . "】"))))))

(test nav-defun-name-extracts-the-name
  (flet ((sym (s) (clautolisp.autolisp-runtime:intern-autolisp-symbol s)))
    (is (string= "FOO" (clautolisp.ui.dumb::nav-defun-name
                        (list (sym "DEFUN") (sym "FOO") '()))))
    (is (string= "BAR" (clautolisp.ui.dumb::nav-defun-name
                        (list (sym "DEFUN-Q") (sym "BAR") '()))))
    (is (null (clautolisp.ui.dumb::nav-defun-name (list (sym "SETQ") (sym "X") 1))))
    (is (null (clautolisp.ui.dumb::nav-defun-name '(1 2 3))))))

;;; --- virtual breakpoints on a not-yet-loaded file (aldo-pre-debug.issue) ---

(test dumb-ui-virtual-breakpoint-on-a-not-loaded-file
  ;; Browse a file that was never loaded, select a body form, `b': a VIRTUAL
  ;; breakpoint is recorded (no metadata exists). `lb' lists it. Loading the
  ;; file and instrumenting the function arms it as a real breakpoint on the
  ;; session's thread-debug-info, at the recorded form.
  (let ((path (uiop:tmpize-pathname (merge-pathnames "clal-vb-test.lsp" (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (with-open-file (s path :direction :output :if-exists :supersede
                                   :if-does-not-exist :create)
             (write-string (format nil "(defun vbfn (x)~%  (setq x (+ x 1))~%  x)~%") s))
           (let* ((context (fresh-context))
                  (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
                  (output (make-string-output-stream))
                  (input (make-string-input-stream (format nil "d~%d~%b~%lb~%q~%")))
                  (ui (clautolisp.ui.dumb:make-dumb-ui :input input :output output))
                  (session (clautolisp.debug.ui:start-session
                            :ui ui :thread-info ti :context context))
                  (file (namestring (truename path))))
             ;; browse the (unloaded) file: d into the defun, d onto the
             ;; first body form, b -> virtual breakpoint, lb lists it right
             ;; from the navigator (the fall-through built-ins must see the
             ;; UI outside a stop), q leave
             (let ((clautolisp.autolisp-runtime.internal:*active-evaluation-context* context))
               (clautolisp.debug.ui:ui-open-navigation-request
                ui session (list :file file 1)))
             (let ((out (get-output-stream-string output)))
               (is (contains out "virtual breakpoint vb"))
               (is (contains out "armed when the file is loaded"))
               (is (contains out "virtual — arms when the file is loaded")))
             (is (= 1 (length (clautolisp.debug:list-virtual-breakpoints))))
             (is (null (clautolisp.debug:list-breakpoints ti)))
             ;; `lb' shows the pending virtual breakpoint
             (clautolisp.debug.ui:ui-run-command ui session "lb")
             (is (contains (get-output-stream-string output)
                           "virtual — arms when the file is loaded"))
             ;; now LOAD the file (tracked) and instrument, as the first call
             ;; under the debug session would: the virtual breakpoint arms.
             (clautolisp.source:with-source-tracking ()
               (dolist (form (clautolisp.autolisp-runtime:read-runtime-from-string
                              (uiop:read-file-string file) :source-name file))
                 (clautolisp.autolisp-runtime:autolisp-eval form context)))
             (let ((md (clautolisp.debug:instrument-usubr
                        (clautolisp.autolisp-runtime:lookup-function
                         (rt-sym "VBFN") context))))
               (is (null (clautolisp.debug:list-virtual-breakpoints)))
               (let ((bps (clautolisp.debug:list-breakpoints ti)))
                 (is (= 1 (length bps)))
                 (let ((pos (clautolisp.debug:form-id-position
                             md (clautolisp.debug:breakpoint-form-id (first bps)))))
                   ;; armed on the selected (setq …) — line 2
                   (is (= 2 (clautolisp.source:source-position-start-line pos))))))))
      (ignore-errors (delete-file path)))))

(test dumb-ui-delete-removes-a-virtual-breakpoint
  ;; `delete vbN' drops a pending virtual breakpoint; a bare `delete'
  ;; clears them along with the real ones.
  (let* ((context (fresh-context))
         (ti (clautolisp.debug:make-thread-debug-info :debug-flag t))
         (output (make-string-output-stream))
         (ui (clautolisp.ui.dumb:make-dumb-ui :input (make-string-input-stream "")
                                              :output output))
         (session (clautolisp.debug.ui:start-session
                   :ui ui :thread-info ti :context context))
         (vb (clautolisp.debug:add-virtual-breakpoint ti "x.lsp" "F" 2 3 2)))
    (clautolisp.debug.ui:ui-run-command
     ui session (format nil "delete vb~D" (clautolisp.debug:virtual-breakpoint-id vb)))
    (is (contains (get-output-stream-string output) "deleted virtual breakpoint"))
    (is (null (clautolisp.debug:list-virtual-breakpoints)))
    ;; a bare delete clears pending virtual breakpoints too
    (clautolisp.debug:add-virtual-breakpoint ti "x.lsp" "F" 2 3 2)
    (clautolisp.debug.ui:ui-run-command ui session "delete")
    (is (null (clautolisp.debug:list-virtual-breakpoints)))))

;;; --- DIRECTORY-LISTING :column — the ls -C grid (aldo-pre-debug.issue) ---

(test nav-render-dir-column-mode-is-a-grid
  ;; :column lays the windowed names out in an ls -C-like column-major grid
  ;; (issue note 1: LONG (ls -l), COLUMN (ls -C), SHORT (ls -1)); the
  ;; selection keeps its `>' marker.
  (let ((entries (coerce (mapcar (lambda (n) (list :name n :path n :dir-p nil :lsp-p t))
                                 '("../" "alpha.lsp" "beta.lsp" "gamma.lsp"
                                   "delta.lsp" "epsilon.lsp"))
                         'simple-vector)))
    (unwind-protect
         (progn
           (clautolisp.debug.ui:config-set :directory-listing :column)
           (let* ((output (make-string-output-stream))
                  (ui (clautolisp.ui.dumb:make-dumb-ui
                       :input (make-string-input-stream "") :output output))
                  (loc (clautolisp.ui.dumb::make-nav-loc
                        :kind :dir :dir "/tmp/" :entries entries :index 2)))
             (clautolisp.ui.dumb::nav-render-dir ui loc)
             (let* ((out (get-output-stream-string output))
                    (lines (remove "" (uiop:split-string out :separator '(#\Newline))
                                   :test #'string=)))
               ;; the selection is marked
               (is (contains out "> beta.lsp"))
               ;; a grid: fewer entry lines than entries, i.e. at least one
               ;; line carries several names
               (is (< (length lines) (1+ (length entries))))
               (is (some (lambda (line)
                           (and (search "alpha.lsp" line)
                                (or (search "beta.lsp" line)
                                    (search "gamma.lsp" line)
                                    (search "delta.lsp" line)
                                    (search "epsilon.lsp" line)
                                    (search "../" line))))
                         lines)))))
      (clautolisp.debug.ui:reset-aldo-configuration))))

(test nav-render-dir-column-mode-honours-the-window
  ;; :column still applies DIRECTORY-WINDOW: only the windowed entries are
  ;; laid out, with the `...' markers.
  (let ((entries (coerce (loop for i from 1 to 9
                               collect (list :name (format nil "f~D.lsp" i)
                                             :path "x" :dir-p nil :lsp-p t))
                         'simple-vector)))
    (unwind-protect
         (progn
           (clautolisp.debug.ui:config-set :directory-listing :column)
           (clautolisp.debug.ui:config-set :directory-window 1)
           (let* ((output (make-string-output-stream))
                  (ui (clautolisp.ui.dumb:make-dumb-ui
                       :input (make-string-input-stream "") :output output))
                  (loc (clautolisp.ui.dumb::make-nav-loc
                        :kind :dir :dir "/tmp/" :entries entries :index 4)))
             (clautolisp.ui.dumb::nav-render-dir ui loc)
             (let ((out (get-output-stream-string output)))
               (is (contains out "..."))            ; both ends elided
               (is (contains out "f4.lsp"))
               (is (contains out "> f5.lsp"))
               (is (contains out "f6.lsp"))
               (is (not (contains out "f1.lsp")))
               (is (not (contains out "f9.lsp"))))))
      (clautolisp.debug.ui:reset-aldo-configuration))))

;;;; --- ALDO as a window interactor template (windows-and-interactor-templates) ---

(test aldo-template-is-registered
  (let ((tpl (clautolisp.interactor:find-interactor-template "aldo")))
    (is (not (null tpl)))
    (is (eq clautolisp.ui.dumb::*aldo*
            (clautolisp.interactor:interactor-template-interactor tpl)))
    (is (string= "aldo" (clautolisp.interactor:interactor-template-config-name tpl)))))

(test aldo-template-instantiates-over-a-session-bundle
  ;; aldo is a multi-instance UI over the ONE shared session: the constructor
  ;; wires the given session/ui/hit into a fresh ALDO activation.
  (let* ((ctx (clautolisp.interactor:make-template-context
               :target (list :session :the-session :ui :the-ui :hit :the-hit)))
         (act (clautolisp.interactor:instantiate-interactor-template "aldo" ctx))
         (state (clautolisp.interactor:activation-state act)))
    (is (eq clautolisp.ui.dumb::*aldo* (clautolisp.interactor:activation-interactor act)))
    (is (eq :the-session (clautolisp.ui.dumb::aldo-state-session state)))
    (is (eq :the-ui (clautolisp.ui.dumb::aldo-state-ui state)))
    (is (eq :the-hit (clautolisp.ui.dumb::aldo-state-hit state)))
    ;; a fresh instance is named after the template's display-name
    (is (string= "Aldo debugger" (clautolisp.interactor:activation-name act)))))

(test two-aldo-instances-share-the-debugger-not-their-state
  ;; the singleton split: two instances of the "aldo" template over ONE
  ;; session (the shared debugger) each get a command side of their own -- a
  ;; fresh dumb-ui with its own display list, step repeat and browse stack --
  ;; and distinct instance names.
  (let* ((out1 (make-string-output-stream))
         (a1 (clautolisp.interactor:instantiate-interactor-template
              "aldo" (clautolisp.interactor:make-template-context
                      :target (list :session :the-session :output out1))))
         (a2 (clautolisp.interactor:instantiate-interactor-template
              "aldo" (clautolisp.interactor:make-template-context :target (list :session :the-session))
              :existing-names (list (clautolisp.interactor:activation-label a1))))
         (s1 (clautolisp.interactor:activation-state a1))
         (s2 (clautolisp.interactor:activation-state a2))
         (u1 (clautolisp.ui.dumb:aldo-state-ui s1))
         (u2 (clautolisp.ui.dumb:aldo-state-ui s2)))
    (is (eq :the-session (clautolisp.ui.dumb:aldo-state-session s1)))
    (is (eq :the-session (clautolisp.ui.dumb:aldo-state-session s2)))
    (is (typep u1 'clautolisp.ui.dumb:dumb-ui))
    (is (typep u2 'clautolisp.ui.dumb:dumb-ui))
    (is (not (eq u1 u2)))
    ;; the plist's :output stream is the instance's own
    (is (eq out1 (clautolisp.ui.dumb::dumb-ui-output u1)))
    (setf (clautolisp.ui.dumb:dumb-ui-last-step-command u1) "n")
    (push "x" (clautolisp.ui.dumb:dumb-ui-displays u1))
    (is (null (clautolisp.ui.dumb:dumb-ui-last-step-command u2)))
    (is (null (clautolisp.ui.dumb:dumb-ui-displays u2)))
    (is (string= "Aldo debugger" (clautolisp.interactor:activation-label a1)))
    (is (string= "Aldo debugger<2>" (clautolisp.interactor:activation-label a2)))))
