(in-package #:clautolisp.alv)

(defun array-close-answer (analysis name args facts)
  (if (equal name "ARRAYCLOSE")
      (getf facts :array-dialog-answer)
      (let ((choice (reference-choice analysis name (second args)
                                      '(("YES" "_Y" "_YES") ("NO" "_N" "_NO")))))
        (when choice (string-downcase choice)))))

(defun check-session-command (analysis target name args values facts state issue)
  (declare (ignore values))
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
    ;; End of session checks.
    ))
