(in-package #:clautolisp.alv)

(defun reference-choice (analysis command token options)
  (let ((text (string-literal token)))
    (or (first (find-if (lambda (item) (member text (rest item) :test #'equalp)) options))
        (resolve-option (analysis-dialect analysis) (advanced-option analysis :option-locale "fr_FR")
                        (concatenate 'string "_" command) text (mapcar #'first options)))))

(defun reference-facts (facts session)
  ;; Carry only reference edit facts across these commands.
  (list* :reference-session session
         (loop for key in '(:refclose-result :refedit-result)
               when (getf facts key) append (list key (getf facts key)))))

(defun check-reference-command (analysis name args facts state issue)
  (let ((active (equal "active" (getf facts :reference-session))))
    (cond
      ((member name '("REFEDIT" "-REFEDIT") :test #'equal)
       (cond (active
              (funcall issue "ALV-CMD-097" (first args)
                       "An in-place edit is already active. Finish it with REFCLOSE before opening another" :warning)
              (setf (effect-state-facts state) (reference-facts facts "active")))
             ((and (edge-input-p (second args)) (equal "success" (getf facts :refedit-result)))
              (setf (effect-state-facts state) (reference-facts facts "active")))))
      ((and active (equal name "REFCLOSE"))
       (let ((choice (reference-choice analysis name (second args)
                                       '(("SAVE" "_S" "_SAVE") ("DISCARD" "_D" "_DISCARD"))))
             (outcome (getf facts :refclose-result)))
         (when (and choice outcome)
           (setf (effect-state-facts state)
                 (if (equal "success" outcome)
                     (list :reference-session "inactive")
                     (reference-facts facts "active")))))))))
