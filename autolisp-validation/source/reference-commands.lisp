(in-package #:clautolisp.alv)

(defun reference-choice (analysis command token options)
  (let ((text (string-literal token)))
    (or (first (find-if (lambda (item) (member text (rest item) :test #'equalp)) options))
        (resolve-option (analysis-dialect analysis) (advanced-option analysis :option-locale "fr_FR")
                        (concatenate 'string "_" command) text (mapcar #'first options)))))

(defun reference-facts (facts session)
  ;; Carry only reference edit facts across these commands.
  (let ((missing (gensym)))
    (list* :reference-session session
           (loop for key in '(:refclose-result :refedit-result :host-only :refset-result :restricted-additions
                               :reference-changes :xref-source :writable-drawings)
                 for value = (getf facts key missing)
                 unless (eq missing value) append (list key value)))))

(defun restricted-additions (facts choice inputs)
  (let ((pending (getf facts :restricted-additions))
        (selection (named-selection inputs)))
    (cond ((equal "failed" (getf facts :refset-result)) pending)
          ((and choice selection (equal "success" (getf facts :refset-result)))
           (dolist (item selection pending)
             (when (selected-entity-p item facts :host-only)
               (if (equal choice "ADD")
                   (pushnew item pending :key #'name-of :test #'equal)
                   (setf pending (remove (name-of item) pending :key #'name-of :test #'equal)))))))))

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
      ((equal name "REFSET")
       (let ((choice (reference-choice analysis name (second args)
                                       '(("ADD" "_A" "_ADD") ("REMOVE" "_R" "_REMOVE")))))
         (when (and choice (equal "inactive" (getf facts :reference-session)))
           (funcall issue "ALV-CMD-100" (first args)
                    "REFSET requires an active in-place edit. Start REFEDIT before changing the working set" :warning))
         (when active
           (setf (effect-state-facts state)
                 (list* :restricted-additions (restricted-additions facts choice (cddr args))
                        (reference-facts facts "active"))))))
      ((and active (equal name "REFCLOSE"))
       (let ((choice (reference-choice analysis name (second args)
                                       '(("SAVE" "_S" "_SAVE") ("DISCARD" "_D" "_DISCARD"))))
             (outcome (getf facts :refclose-result)))
         (when (and (equal choice "SAVE") (equal outcome "success") (getf facts :xref-source))
           (dolist (item (getf facts :restricted-additions))
             (funcall issue "ALV-CMD-101" item
                      "REFSET adds this host-only object to the saved external reference. Exclude it before saving"
                      :warning)))
         (when (and (equal choice "SAVE") (getf facts :xref-source))
           (let* ((missing (gensym)) (allowed (getf facts :writable-drawings missing))
                  (path (getf facts :xref-source)))
             (unless (or (eq allowed missing) (member path allowed :test #'equal))
               (funcall issue "ALV-CMD-098" (second args)
                        (format nil "REFCLOSE Save would write ~A outside the authorized drawing set" path)
                        :warning))))
         (when (and (equal choice "DISCARD") (equal "success" outcome)
                    (equal "required" (getf facts :reference-changes)))
           (funcall issue "ALV-CMD-099" (second args)
                    "REFCLOSE Discard abandons edits required later. Verify authorization before saving them" :warning))
         (when (and choice outcome)
           (setf (effect-state-facts state)
                 (if (equal "success" outcome)
                     (list :reference-session "inactive")
                     (reference-facts facts "active")))))))))

(defun synchronized-block-input (inputs facts)
  ;; Cador %cmd-attsync and the Select Yes/No probes use different
  ;; confirmation protocols for named definitions and picked inserts.
  (let ((method (string-literal (first inputs))) (item (second inputs)))
    (cond ((and (member method '("_N" "_NAME") :test #'equalp)
                (getf facts :attribute-block) (string-literal item)
                (string-equal (getf facts :attribute-block) (string-literal item)))
           item)
          ((and (member method '("" "_S" "_SELECT") :test #'equalp)
                (member (string-literal (third inputs)) '("" "_Y" "_YES") :test #'equalp))
           (let ((insert (if (and (equal "LIST" (operator-name item))
                                  (= 3 (length (form-items item)))
                                  (protocol-point-p (third (form-items item))))
                             (second (form-items item)) item)))
             (when (selected-entity-p insert facts :attribute-inserts) insert))))))

(defun check-attribute-sync (args facts issue)
  (let ((block (synchronized-block-input (rest args) facts)))
    (when block
      (when (and (equal "success" (getf facts :attsync-result))
                 (equal "overridden" (getf facts :attribute-format))
                 (equal "preserve" (getf facts :format-use)))
        (funcall issue "ALV-CMD-103" block
                 "ATTSYNC removes per-insert formatting. Capture and restore required ATTEDIT overrides" :warning))
      (when (and (equal "success" (getf facts :attsync-result))
                 (getf facts :attribute-xdata) (equal "preserve" (getf facts :xdata-use)))
        (funcall issue "ALV-CMD-104" block
                 (format nil "ATTSYNC removes attribute XData. Capture and restore the data for ~{~A~^, ~}"
                         (getf facts :attribute-xdata)) :warning))
      (when (and (equal "new-default" (getf facts :attribute-use))
                 (stringp (getf facts :attribute-value)) (stringp (getf facts :attribute-default))
                 (not (equal (getf facts :attribute-value) (getf facts :attribute-default))))
        (funcall issue "ALV-CMD-102" block
                 "ATTSYNC keeps existing attribute values. Update the values explicitly for existing inserts" :warning)))))
