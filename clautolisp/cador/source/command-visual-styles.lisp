;;;; command-visual-styles.lisp -- -VISUALSTYLES: shows the view in a visual style, saves, renames and deletes styles.
;;;; Measured 2026-12-29 on AutoCAD 2022 and BricsCAD V25: probes/sunset/probe-visual-styles.lsp, -2 and -3.

(in-package #:clautolisp.cador)

(defun %own-visual-style-p (name)
  "Whether NAME is one of the styles that every drawing has."
  (member name (third (assoc :visualstyles *purged-dictionaries*)) :test #'string-equal))

(defun %style-in-view (host)
  "The handle of the visual style of the current viewport of the tab Model."
  (let ((record (cador-find-table-record host :vport "*Active"))) (and record (%group (symbol-table-record-data record) 348))))

(defun %answer-style-name (host check)
  "The next answer that names a style, as CHECK takes it: that gives NIL, or the reason to refuse it. RETURN gives \"\"; ? lists the
styles."
  (loop
    (let ((name (%answer-line host)))
      (cond ((equal "?" name) (loop for (style) in (%styles-of-view host) do (%say "~A" style)))
            (t (let ((reason (funcall check name)))
                 (if reason (%note-refused-input "~A, for -VISUALSTYLES: ~A" name reason) (return name))))))))

(defun %save-visual-style (host)
  "The view's style under another name. AutoCAD shows the view in the new one, and takes the names of its own styles too."
  (let* ((dictionary (%named-object-handle host "ACAD_VISUALSTYLE")) (seen (%style-in-view host)) (style (%object-of host seen))
         (bricscad (%command-bricscad-p)))
    (when (or (not (eql 1 (%sysvar-value host "TILEMODE" 1))) (null style) (eql 4 (%entity-group-value style 70)))
      (%command-notice host "only the visual style of a view of the model that is no 2D wireframe can be saved")
      (throw 'no-more-answers nil))
    (loop
      (let* ((name (%answer-style-name host (lambda (name)
                                              (cond ((%refused-record-name-p name) "no name for a style")
                                                    ((and bricscad (%own-visual-style-p name)) "a style of every drawing")))))
             (old (cdr (assoc name (%styles-of-view host) :test #'string-equal)))
             (key (cond ((or (null old) (and (not bricscad) (%own-visual-style-p name))) :yes)
                        (bricscad (if (%answer-yes-p nil) :yes :no))
                        (t (or (nth-value 1 (%answer '() '(:yes "y" "yes") '(:no "n" "no") '(:retry "r" "retry"))) :retry)))))
        (when (eq :no key) (return))
        (when (eq :yes key)
          (when (%input-ended-early-p) (return))
          (when (and old (not bricscad) (not (%own-visual-style-p name)) (gethash (princ-to-string old) (%objects-in-use host)))
            (%command-notice host "the visual style ~A is in use and can't be replaced" name)
            (return))
          (%report-edit-option "Save of -VISUALSTYLES" "the view gets the new style" "the view keeps its style, whose name the new one has too in its group 2")
          (let ((data (remove-if (lambda (pair) (member (car pair) '(-1 5))) (entity-handle-data style))))
            (unless bricscad (setf data (%put-group (%put-group data 2 name) 70 10)))
            (if old
                (let ((replaced (%object-of host old)))
                  (setf (entity-handle-data replaced) (append (remove-if-not (lambda (pair) (member (car pair) '(-1 5))) (entity-handle-data replaced)) data)))
                (clautolisp.drawing:dictionary-add-entry (cador-active-drawing host) dictionary name (setf old (%new-object host data))))
            (unless bricscad
              (let ((record (cador-find-table-record host :vport "*Active")))
                (setf (symbol-table-record-data record) (%put-group (symbol-table-record-data record) 348 old)))))
          (return))))))

(defun %rename-visual-style (host)
  (let* ((dictionary (%named-object-handle host "ACAD_VISUALSTYLE"))
         (old (%answer-style-name host (lambda (name)
                                         (cond ((not (assoc name (%styles-of-view host) :test #'string-equal)) "there is no such style")
                                               ((%own-visual-style-p name) "a style of every drawing")))))
         (new (%answer-style-name host (lambda (name)
                                         (cond ((%refused-record-name-p name) "no name for a style")
                                               ((and (not (%command-bricscad-p)) (%own-visual-style-p name)) nil)
                                               ((assoc name (%styles-of-view host) :test #'string-equal) "there is such a style already"))))))
    ;; AutoCAD ends without a word when the name is that of one of its own styles; the group 2 keeps the old name
    (unless (or (%input-ended-early-p) (%own-visual-style-p new)) (%rename-dictionary-entry host dictionary old new))))

(defun %delete-visual-style (host)
  "AutoCAD asks whether it is meant, and for another name after No; RETURN ends it. BricsCAD does it at once."
  (let ((bricscad (%command-bricscad-p)))
    (loop
      (let* ((name (%answer-style-name host (lambda (name)
                                              (cond ((and (equal "" name) (not bricscad)) nil)
                                                    ((not (assoc name (%styles-of-view host) :test #'string-equal)) "there is no such style")
                                                    ((%own-visual-style-p name) "a style of every drawing")))))
             (handle (cdr (assoc name (%styles-of-view host) :test #'string-equal)))
             (used (and handle (gethash (princ-to-string handle) (%objects-in-use host)))))
        (when (null handle) (return))
        (when used (%command-notice host "the visual style ~A is in use" name))
        (cond (used (when bricscad (return)))
              ((or bricscad (%answer-yes-p nil))
               (unless (%input-ended-early-p)
                 (%report-edit-option "Delete of -VISUALSTYLES" "it asks whether it is meant" "the style goes at once")
                 (%erase-dictionary-object host handle))
               (return)))))))

(defun %cmd-visualstyles (host tokens)
  "-VISUALSTYLES: set Current, Save as, Rename, Delete, or ?."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (loop
        (case (nth-value 1 (%answer '() '(:current "c" "current" "set current") '(:save "s" "save" "saveas" "save as") '(:rename "r" "rename")
                                    '(:delete "d" "delete") '(:list "?")))
          (:current (if (eql 1 (%sysvar-value host "TILEMODE" 1))
                        (setf *answers* (%cmd-vscurrent host *answers*))
                        (%command-notice host "visual styles are kept for the viewports of the tab Model only"))
           (return))
          (:save (%save-visual-style host) (return))
          (:rename (%rename-visual-style host) (return))
          (:delete (%delete-visual-style host) (return))
          ;; the first question comes again
          (:list (loop for (style) in (%styles-of-view host) do (%say "~A" style)))
          (t (return)))))
    *answers*))

(define-cador-command "-VISUALSTYLES" '%cmd-visualstyles)
