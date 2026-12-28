(in-package #:clautolisp.alv)

(defun array-close-answer (analysis name args facts)
  (if (equal name "ARRAYCLOSE")
      (getf facts :array-dialog-answer)
      (let ((choice (reference-choice analysis name (second args)
                                      '(("YES" "_Y" "_YES") ("NO" "_N" "_NO")))))
        (when choice (string-downcase choice)))))

(defun executable-command-input (name args values facts)
  (let* ((file (member name '("SCRIPT" "SCRIPTCALL") :test #'equal))
         (value (second values))
         (input (if (stringp value) value (second (mesh-row (second args) facts :code-inputs)))))
    (cond ((and file (or (eql 1 (getf facts :filedia)) (equal input "~")))
           (values (getf facts :selected-script) (first args)))
          ((and file (not (eql 0 (getf facts :filedia)))) nil)
          ((and input (plusp (length input))) (values input (second args))))))

(defun track-script-recording (name token facts state issue)
  (let ((phase (getf facts :script-recording))
        (required (getf facts :capture-commands)))
    (cond ((equal name "RECSCRIPT")
           (setf phase (cond ((equal "saved" (getf facts :record-start)) "active")
                             ((equal "cancelled" (getf facts :record-start)) phase))))
          ((equal name "STOPSCRIPT")
           (when (equal phase "idle")
             (funcall issue "ALV-CMD-508" token
                      "No script recording is active. Start RECSCRIPT and save the script file before stopping"
                      :warning))
           (when phase (setf phase "idle")))
          ((and name (equal phase "idle") (member name required :test #'string-equal))
           (funcall issue "ALV-CMD-508" token
                    "This required command is outside the recording interval. Capture it between RECSCRIPT and STOPSCRIPT"
                    :warning)))
    (when (and phase
               (or (member name '("RECSCRIPT" "STOPSCRIPT" "LINE" "PLINE" "ARC" "CIRCLE" "TEXT"
                                  "MOVE" "COPY" "ERASE" "ROTATE" "RECTANG" "TRIM" "ZOOM") :test #'equal)
                   (and name (member name required :test #'string-equal))))
      (setf (effect-state-facts state)
            (list* :script-recording phase :capture-commands required (effect-state-facts state))))))

(defun check-session-command (analysis target name args values facts state issue)
  (cond
    ((and (equal name "ARRAYEDIT") (edge-input-p (second args))
          (reference-choice analysis name (third args) '(("SOURCE" "_S" "_SOURCE")))
          (equal "started" (getf facts :array-checkout)))
     (setf (effect-state-facts state)
           (list :arrayeditstate 1 :array-dialog-answer (getf facts :array-dialog-answer)
                 :array-source-use (getf facts :array-source-use))))
    ((or (equal name "ARRAYCLOSE")
         (and (eq target :bricscad-v25) (equal name "-ARRAYCLOSE")))
     (case (getf facts :arrayeditstate)
       (0 (funcall issue "ALV-CMD-503" (first args)
                   "No array source edit is active. Start ARRAYEDIT Source and verify ARRAYEDITSTATE before closing"
                   :warning))
       (1 (let ((answer (array-close-answer analysis name args facts)))
            (when (and (equal answer "no") (equal "modified" (getf facts :array-source-use)))
              (funcall issue "ALV-CMD-504" (if (equal name "ARRAYCLOSE") (first args) (second args))
                       "No discards the source edits needed later. Save them and verify the resulting array"
                       :warning))
            (when answer
              (setf (effect-state-facts state)
                    (if (equal answer "cancel")
                        (list :arrayeditstate 1 :array-source-use (getf facts :array-source-use))
                        (list :arrayeditstate 0))))))))
    ((and (target-matches-p target :autocad)
          (member name '("ACTUSERINPUT" "ACTUSERMESSAGE" "-ACTUSERMESSAGE" "ACTSTOP") :test #'equal)
          (equal "batch" (getf facts :interaction)))
     (cond ((and (not (equal name "ACTSTOP"))
                 (equal "inserted" (getf facts :macro-step)))
            (funcall issue "ALV-CMD-505" (first args)
                     (if (equal name "ACTUSERINPUT")
                         "Playback waits for user input. Supply a deterministic value for unattended execution"
                         "Playback waits for message dismissal. Remove the dialog or allow interactive playback")
                     :warning))
           ((and (equal name "ACTSTOP") (equal "recording" (getf facts :recorder-phase))
                 (equal "dialog" (getf facts :macro-save-ui)))
            (funcall issue "ALV-CMD-505" (first args)
                     "Stopping recording opens the macro save dialog. Verify suppression or allow interactive completion"
                     :warning))))
    ((and (security-checks-p analysis) (equal "untrusted" (getf facts :script-origin))
          (or (member name '("SCRIPT" "SHELL") :test #'equal)
              (and (target-matches-p target :autocad)
                   (member name '("SCRIPTCALL" "WEBLOAD") :test #'equal))))
     (multiple-value-bind (input token) (executable-command-input name args values facts)
       (when (and input (not (member (list input (getf facts :script-identity))
                                     (getf facts :approved-scripts) :test #'equal)))
         (funcall issue "ALV-CMD-506" token
                  "Untrusted input reaches an execution command. Verify the exact input, identity and dependencies before use"
                  :warning))))
    ((and (equal "batch" (getf facts :interaction))
          (equal "recursive" (getf facts :script-repeat))
          (equal "none" (getf facts :script-stop))
          (or (equal name "RSCRIPT")
              (let ((token (string-literal (first args))))
                (and token (uiop:string-prefix-p "'" token)
                     (equal "RSCRIPT" (command-identity (subseq token 1) target "en_US"))))))
     (funcall issue "ALV-CMD-507" (first args)
              "RSCRIPT re-enters this script without a permitted stop. Bound the repetitions or arrange authorized cancellation"
              :warning))
    ;; End of session checks.
    ))
