(in-package #:clautolisp.autolisp-builtins-core)

;;;; The functions of the Express Tools on the registry, on programs, and those that ask the user. They follow the
;;;; descriptions of Autodesk and Bricsys: a probe would change the registry, start programs or wait for a pick.

;;; Programs

(defvar *express-programs* '()
  "The programs ACET-SYS-SPAWN started and did not wait for: (PID . PROCESS-INFO).")

(defun %express-exit-code (process milliseconds)
  "The exit code of PROCESS, or -1 when it still runs after MILLISECONDS (nil: no limit)."
  (loop with end = (and milliseconds (+ (get-internal-real-time) (* milliseconds internal-time-units-per-second 1/1000)))
        while (and end (uiop:process-alive-p process))
        do (when (>= (get-internal-real-time) end) (return-from %express-exit-code -1))
           (sleep 0.01))
  (or (uiop:wait-process process) -1))

;;; Questions

(defun %express-default-button (type)
  "The number of the button of a message box of TYPE that RETURN presses."
  (let ((buttons (case (logand type 15) (1 '(1 2)) (2 '(3 4 5)) (3 '(6 7 2)) (4 '(6 7)) (5 '(4 2)) (t '(1)))))
    (or (nth (logand 3 (ash type -8)) buttons) (first buttons))))

(defun %express-pick (prompt flags keywords filter locked operator)
  "ENTSEL until it gives a keyword, nothing, or an object that passes FILTER and is not on a locked layer (unless LOCKED)."
  (loop
    (when (or flags keywords)
      (builtin-initget (or flags 0) (or keywords (make-autolisp-string ""))))
    (let ((pick (if prompt (builtin-entsel prompt) (builtin-entsel))))
      (when (atom pick) (return pick))
      (let ((data (builtin-entget (first pick))))
        (cond ((and (not locked) (%express-locked-p (%express-group 8 data) operator))
               (builtin-prompt (make-autolisp-string (format nil "~%The object is on a locked layer.~%"))))
              ((%express-matches-p data filter) (return pick))
              (t (builtin-prompt (make-autolisp-string (format nil "~%The object is not of the kind asked for.~%")))))))))

(defun %express-ask-points (first next)
  "The points given one after the other, until none is."
  (loop for point = (builtin-getpoint (make-autolisp-string first))
          then (builtin-getpoint point (make-autolisp-string next))
        while (consp point) collect point))

(%define-express-functions
 ;; The registry
 (("ACET-REG-GET") (key &optional name)
  ;; a root that is none gives nil, and so does an empty key on BricsCAD (probe-unmeasured-functions-2.lsp, 2027-01-01)
  (let ((text (%express-text key operator)))
    (if (or (and (string= text "") (%bricscad-product-p))
            (and (string/= text "") (string/= "HKEY" (subseq (string-upcase text) 0 (min 4 (length text))))))
        nil
        (builtin-vl-registry-read key name))))
 (("ACET-REG-PUT") (key &optional name value)
  (when name (require-string name operator))
  (when value (require-string value operator))
  (%express-truth (builtin-vl-registry-write key name value)))
 (("ACET-REG-DEL") (key &optional name)
  ;; a key that has others in it stays, and so does a root
  (let ((text (string-right-trim "\\" (%express-text key operator))))
    (if (or name (and (find #\\ text) (null (builtin-vl-registry-descendents (make-autolisp-string text)))))
        (builtin-vl-registry-delete (make-autolisp-string text) name)
        nil)))
 (("ACET-REG-MACHINE-PRODKEY") () (builtin-vlax-machine-product-key))
 (("ACET-REG-USER-PRODKEY") () (builtin-vlax-user-product-key))
 (("ACET-REG-PRODKEY") () (builtin-vlax-product-key))
 ;; Programs
 (("ACET-SYS-SLEEP") (milliseconds)
  ;; BricsCAD takes a real, and refuses a number less than 0 (probe-sleep-functions.lsp, 2027-01-01)
  (let ((time (if (and (floatp milliseconds) (%bricscad-product-p) (< (abs milliseconds) 1d9))
                  (truncate milliseconds)
                  (require-int32 milliseconds operator))))
    (when (and (minusp time) (%bricscad-product-p))
      (signal-builtin-argument-error :invalid-integer-argument operator "~A expects a time of 0 or more, got ~D." operator time))
    (sleep (/ (max 0 time) 1000))
    nil))
 (("ACET-SYS-COMMAND") (command)
  (let ((text (%express-text command operator)))
    (finish-output)
    (or (ignore-errors (nth-value 2 (uiop:run-program text :force-shell t :output *standard-output* :error-output *standard-output*
                                                           :ignore-error-status t)))
        -1)))
 (("ACET-SYS-SPAWN") (flags command &rest arguments)
  ;; 1: wait for the end; 2, minimized, means nothing here
  (let ((flags (require-int32 flags operator))
        (words (mapcar (lambda (word) (%express-text word operator)) (cons command arguments))))
    (or (and (%program-launchable-p (first words))
             (ignore-errors
              (let ((process (uiop:launch-program words :output nil :error-output nil)))
                (if (logtest 1 flags)
                    (%express-exit-code process nil)
                    (let ((pid (uiop:process-info-pid process)))
                      (push (cons pid process) *express-programs*)
                      pid)))))
        -1)))
 (("ACET-SYS-WAIT") (pid &optional milliseconds)
  (let ((process (cdr (assoc (require-int32 pid operator) *express-programs*)))
        (milliseconds (and milliseconds (require-int32 milliseconds operator))))
    (if process (%express-exit-code process milliseconds) -1)))
 (("ACET-SYS-TERM") (pid)
  ;; only a program ACET-SYS-SPAWN started
  (let ((process (cdr (assoc (require-int32 pid operator) *express-programs*))))
    (when (and process (uiop:process-alive-p process))
      (uiop:terminate-process process)
      (uiop:wait-process process)
      (autolisp-true))))
 ;; Keys, sound and windows: no key is down, and there is no window to bring forward
 (("ACET-SYS-KEYSTATE") (code)
  (let ((code (require-int32 code operator)))
    (when (and (not (<= 0 code 255))
               (not (%express-autocad-does-p operator (lambda () (format nil "the code ~D" code)) "0" "an error")))
      (signal-builtin-argument-error :invalid-integer-argument operator "~A expects a code from 0 to 255, got ~D." operator code))
    0))
 (("ACET-SYS-CONTROL-DOWN" "ACET-SYS-SHIFT-DOWN" "ACET-SYS-LMOUSE-DOWN" "ACET-SYS-MMOUSE-DOWN" "ACET-SYS-RMOUSE-DOWN") () nil)
 (("ACET-SYS-FOREGROUND") () nil)
 (("ACET-SYS-BEEP") (sound) 
  (require-int32 sound operator)
  (when (interactive-stream-p *standard-output*) (write-char (code-char 7)) (finish-output))
  nil)
 ;; Messages
 (("ACET-ALERT") (message) (builtin-alert message))
 (("ACET-HELP") (&optional topic) (when topic (require-string topic operator)) (builtin-help topic))
 (("ACET-UI-MESSAGE") (message &optional caption type)
  (format t "~&~A: ~A~%" (if caption (%express-text caption operator) "Error") (%express-text message operator))
  (%express-default-button (if type (require-int32 type operator) 0)))
 (("ACET-UI-STATUS") (&optional (message nil message-p) caption)
  ;; probe-unmeasured-functions-2.lsp, 2027-01-01
  (when (and message-p (null message) (%autocad-product-p)) (%express-text message operator))
  (let ((caption (and caption (%express-text caption operator))))
    (when message (format t "~&~@[~A: ~]~A~%" caption (%express-text message operator))))
  nil)
 ;; Questions
 (("ACET-UI-GET-LONG-NAME") (message) (builtin-getstring (autolisp-true) message))
 (("ACET-UI-GETCORNER") (point) (builtin-getcorner point (make-autolisp-string (format nil "~%Other corner: "))))
 (("ACET-UI-M-GET-NAMES") (settings)
  ;; (SPACES PROMPT KEYWORDS)
  (destructuring-bind (&optional spaces prompt keywords &rest more) (require-proper-list settings operator)
    (declare (ignore more))
    (let ((names (mapcar (lambda (name) (string-upcase (%express-text name operator))) (require-proper-list keywords operator))))
      (loop
        (let* ((line (builtin-getstring spaces prompt))
               (patterns (and line (remove "" (mapcar (lambda (part) (string-upcase (string-trim " " part)))
                                                      (uiop:split-string (autolisp-string-value line) :separator ","))
                                           :test #'string=)))
               (found '()))
          (when (null patterns) (return nil))
          (dolist (pattern patterns)
            (dolist (name names) (when (wcmatch-pattern-p name pattern) (pushnew name found :test #'string=))))
          (when found (return (mapcar #'make-autolisp-string (nreverse found))))
          (builtin-prompt (make-autolisp-string (format nil "~%No match.~%"))))))))
 (("ACET-UI-ENTSEL") (settings)
  ;; (PROMPT FLAGS KEYWORDS WINDOW FILTER LOCKED); there is no second corner to ask for when nothing is picked
  (destructuring-bind (&optional prompt flags keywords window filter locked &rest more) (require-proper-list settings operator)
    (declare (ignore window more))
    (%express-pick prompt flags keywords (require-proper-list filter operator) locked operator)))
 (("ACET-UI-SINGLE-SELECT") (filter locked)
  (%express-pick nil nil nil (require-proper-list filter operator) locked operator))
 (("ACET-UI-FENCE-SELECT") () (%express-ask-points (format nil "~%First fence point: ") (format nil "~%Next point: ")))
 (("ACET-UI-POLYGON-SELECT") (mode)
  (declare (ignore mode))
  (%express-ask-points (format nil "~%First polygon point: ") (format nil "~%Next point: "))))
