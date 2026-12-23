(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;; --- Phase 14b: end-to-end reactor dispatch through cador ----

(test cador-entmake-fires-acdb-objectappended
  (let* ((mock (make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let ((records (clautolisp.autolisp-runtime:call-with-event-trace
                    session
                    (lambda ()
                      (host-entmake mock (list (cons 0 "LINE")
                                                (cons 8 "0")
                                                (cons 10 '(0 0 0))
                                                (cons 11 '(1 1 0))))))))
      (is (find :vlr-objectappended records :key #'fourth)))))

(test cador-entmod-fires-objectmodified
  (let* ((mock (make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let* ((data (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                                          (cons 10 '(0 0 0)) (cons 11 '(1 1 0)))))
           (ename (cdr (first data)))
           (records (clautolisp.autolisp-runtime:call-with-event-trace
                     session
                     (lambda ()
                       (host-entmod mock
                                     (cons (cons -1 ename)
                                           (list (cons 0 "LINE")
                                                 (cons 8 "Modified"))))))))
      (is (find :vlr-objectmodified records :key #'fourth))
      (is (find :vlr-modified records :key #'fourth)))))

(test cador-setvar-fires-sysvar-events
  (let* ((mock (make-cador))
         (session (clautolisp.autolisp-runtime:evaluation-context-session
                   (clautolisp.autolisp-runtime:default-evaluation-context))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let ((records (clautolisp.autolisp-runtime:call-with-event-trace
                    session
                    (lambda ()
                      (host-setvar mock "CMDECHO" 0)))))
      (is (find :vlr-sysvarwillchange records :key #'fourth))
      (is (find :vlr-sysvarchanged records :key #'fourth)))))

(test reactor-fires-on-cador-mutation
  ;; Register an acdb reactor on the active document, mutate an
  ;; entity through cador, assert the reactor's callback ran.
  (let* ((mock (make-cador))
         (context (clautolisp.autolisp-runtime:default-evaluation-context))
         (session (clautolisp.autolisp-runtime:evaluation-context-session context))
         (document (clautolisp.autolisp-runtime:runtime-session-current-document
                    session))
         (fired-events '())
         (callback (clautolisp.autolisp-runtime:make-autolisp-subr
                    "ON-MOD"
                    ;; AutoLISP callback convention: (reactor params); the
                    ;; firing event name is read from *current-reaction-name*.
                    (lambda (reactor args)
                      (declare (ignore reactor args))
                      (push clautolisp.autolisp-runtime:*current-reaction-name*
                            fired-events)))))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (let ((reactor (clautolisp.autolisp-runtime:make-reactor :kind :acdb)))
      (setf (gethash :vlr-objectappended
                     (clautolisp.autolisp-runtime:reactor-callbacks reactor))
            callback)
      (setf (gethash :vlr-objectmodified
                     (clautolisp.autolisp-runtime:reactor-callbacks reactor))
            callback)
      (clautolisp.autolisp-runtime:add-reactor-to-document document reactor))
    (let ((clautolisp.autolisp-runtime.internal::*active-evaluation-context*
           context))
      (let* ((data (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                                            (cons 10 '(0 0 0)) (cons 11 '(1 1 0)))))
             (ename (cdr (first data))))
        (host-entmod mock
                      (cons (cons -1 ename)
                            (list (cons 0 "LINE") (cons 8 "L1"))))))
    (is (member :vlr-objectappended fired-events))
    (is (member :vlr-objectmodified fired-events))))

(test cador-command-fires-commandwillstart-and-commandended
  ;; (command "_.LINE" ...) through cador fires :vlr-commandWillStart then
  ;; :vlr-commandEnded, each with the command name ("LINE"), on BOTH an editor
  ;; (application-scope) and a command (document-scope) reactor -- the AutoCAD
  ;; convention, measured on AutoCAD 2022 (probe-activex-reactors
  ;; 20261223T080555Z; clautolisp-activex-reactor-divergences #6).
  (let* ((mock (make-cador))
         (context (clautolisp.autolisp-runtime:default-evaluation-context))
         (session (clautolisp.autolisp-runtime:evaluation-context-session context))
         (document (clautolisp.autolisp-runtime:runtime-session-current-document
                    session))
         (editor-log '())
         (command-log '())
         (editor-cb (clautolisp.autolisp-runtime:make-autolisp-subr
                     "ED"
                     (lambda (reactor params)
                       (declare (ignore reactor))
                       ;; params is (command-name) as a one-element list of
                       ;; AutoLISP strings; the event is in *current-reaction-name*.
                       (push (cons clautolisp.autolisp-runtime:*current-reaction-name*
                                   (clautolisp.autolisp-runtime:autolisp-string-value
                                    (first params)))
                             editor-log))))
         (command-cb (clautolisp.autolisp-runtime:make-autolisp-subr
                      "CM"
                      (lambda (reactor params)
                        (declare (ignore reactor params))
                        (push clautolisp.autolisp-runtime:*current-reaction-name*
                              command-log))))
         (editor (clautolisp.autolisp-runtime:make-reactor
                  :kind :editor :scope :application))
         (command (clautolisp.autolisp-runtime:make-reactor
                   :kind :command :scope :document)))
    (clautolisp.autolisp-runtime:set-runtime-session-host session mock)
    (setf (gethash :vlr-commandwillstart
                   (clautolisp.autolisp-runtime:reactor-callbacks editor)) editor-cb)
    (setf (gethash :vlr-commandended
                   (clautolisp.autolisp-runtime:reactor-callbacks editor)) editor-cb)
    (setf (gethash :vlr-commandended
                   (clautolisp.autolisp-runtime:reactor-callbacks command)) command-cb)
    (clautolisp.autolisp-runtime:add-reactor-to-session session editor)
    (clautolisp.autolisp-runtime:add-reactor-to-document document command)
    (unwind-protect
         (let ((clautolisp.autolisp-runtime.internal::*active-evaluation-context*
                context))
           (clautolisp.autolisp-host:host-command
            mock (list "_.LINE" "0,0" "1,1" "")))
      (clautolisp.autolisp-runtime:remove-reactor-from-session session editor)
      (clautolisp.autolisp-runtime:remove-reactor-from-document document command))
    ;; editor reactor saw willStart and ended, each carrying "LINE"
    (is (equal "LINE" (cdr (assoc :vlr-commandwillstart editor-log))))
    (is (equal "LINE" (cdr (assoc :vlr-commandended editor-log))))
    ;; the document command reactor also received commandEnded
    (is (member :vlr-commandended command-log))))
