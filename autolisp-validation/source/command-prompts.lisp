(in-package #:clautolisp.alv)

;; Recognize the prompt sequence, not the success of the CAD operation.
;; Only data positions admit computed values. Never guess a keyword,
;; terminator or command name. ALV-CMD-013 still examines dynamic input.
(defun prompt-expression-p (arg value)
  (and (eq value :unknown)
       (or (and (name-of arg) (edge-input-p arg))
           (and (operator-name arg) (not (equal "QUOTE" (operator-name arg)))))))

(defun prompt-text-p (arg value)
  (or (and (stringp value) (plusp (length value)) (not (equal "?" value)))
      (prompt-expression-p arg value)))

(defun prompt-point-p (arg value)
  (or (protocol-point-p arg) (eq value :point) (prompt-expression-p arg value)))

(defun selection-input-p (args values)
  (and (named-selection args)
       (loop for value in values repeat (1- (length args))
             never (or (null value) (stringp value) (member value '(:true :pause :point))
                       (and (consp value) (eq :range (first value)))))))

;; AutoCAD 2022 command-prompts.txt, CHANGE Properties repeats after
;; each property value. Only a final Return leaves the property prompt.
(defun change-input-p (args values)
  (and (member (string-literal (first args)) '("_P" "_PROPERTIES") :test #'equalp)
       (>= (length args) 4)
       (loop for tail on (rest args) by #'cddr
             for data on (rest values) by #'cddr
             for key = (string-literal (first tail))
             do (cond ((null (rest tail)) (return (equal "" key)))
                      ((not (cond
                              ((member key '("_LA" "_LAYER") :test #'equalp)
                               (prompt-text-p (second tail) (second data)))
                              ((member key '("_C" "_COLOR") :test #'equalp)
                               (or (member (string-literal (second tail)) '("_BYLAYER" "_BYBLOCK")
                                           :test #'equalp)
                                   (option-number-p (second tail))
                                   (prompt-expression-p (second tail) (second data))))))
                       (return nil))))))

(defun draworder-input-p (analysis args values)
  ;; Cador command-draw-order.lisp, %cmd-draworder. BricsCAD picks one
  ;; reference, AutoCAD finishes a second selection with Return.
  (let ((key (string-literal (first args))) (target (command-target analysis)))
    (cond ((member key '("_F" "_FRONT" "_B" "_BACK") :test #'equalp) (null (rest args)))
          ((member key '("_A" "_ABOVE" "_U" "_UNDER") :test #'equalp)
           (or (and (not (member target '(:autocad-2022 :autocad-2026 :clautolisp)))
                    (= 2 (length args)) (name-of (second args))
                    (prompt-expression-p (second args) (second values)))
               (and (not (member target '(:bricscad-v25 :bricscad-v26 :bricscad-v27)))
                    (selection-input-p (rest args) (rest values))))))))

(defun selection-dialogue-p (analysis name args values)
  ;; Selection boundaries follow Cador's named picks and the measured
  ;; ROTATE and -BLOCK sequences in the AutoCAD 2022 prompt probe.
  (cond ((equal name "ERASE") (selection-input-p args values))
        ((equal name "COPYBASE")
         (and (prompt-point-p (first args) (first values))
              (selection-input-p (rest args) (rest values))))
        ((equal name "-BLOCK")
         (and (prompt-text-p (first args) (first values))
              (prompt-point-p (second args) (second values))
              (selection-input-p (cddr args) (cddr values))))
        ((member name '("CHANGE" "ROTATE" "DRAWORDER") :test #'equal)
         (let ((end (position "" args :test #'equal :key #'string-literal)))
           (when (and end (selection-input-p (subseq args 0 (1+ end)) values))
             (let ((tail (nthcdr (1+ end) args)) (data (nthcdr (1+ end) values)))
               (cond ((equal name "DRAWORDER") (draworder-input-p analysis tail data))
                     ((equal name "CHANGE") (change-input-p tail data))
                     (t (and (= 2 (length tail))
                             (prompt-point-p (first tail) (first data))
                             (or (option-number-p (second tail))
                                 (prompt-expression-p (second tail) (second data))))))))))))

(defun resource-dialogue-p (analysis name args values issue)
  ;; Cador %cmd-linetype, %cmd-rename, %cmd-purge and
  ;; %unavailable-file-command. A path argument never causes host I/O.
  (flet ((text-at (i) (prompt-text-p (nth i args) (nth i values)))
         (choice (options) (reference-choice analysis name (first args) options)))
    (cond
      ((equal name "NETLOAD") (and (= 1 (length args)) (text-at 0)))
      ((member name '("LINETYPE" "-LINETYPE") :test #'equal)
       (and (= 4 (length args)) (choice '(("LOAD" "_L" "_LOAD")))
            (text-at 1) (or (text-at 2) (equal "" (string-literal (third args))))
            (equal "" (string-literal (fourth args)))))
      ((member name '("RENAME" "-RENAME") :test #'equal)
       (and (= 3 (length args)) (choice '(("BLOCK" "_B" "_BL" "_BLOCK")))
            (text-at 1) (text-at 2)))
      ((equal name "-PURGE")
       (when (and (or (= 3 (length args))
                      (and (= 4 (length args)) (equal "" (string-literal (fourth args)))))
                  (choice '(("BLOCKS" "_B" "_BL" "_BLOCKS")))
                  (text-at 1)
                  (member (string-literal (third args)) '("_N" "_NO") :test #'equalp))
         ;; Yes would start per-object prompts. No completes the sequence.
         (when (fourth args)
           (funcall issue "ALV-CMD-010" (fourth args)
                    "After -PURGE Blocks and No, the extra Return can reach the next prompt"
                    :warning))
         t)))))

(defun style-dialogue-p (analysis name args values)
  ;; Cador %cmd-style supplies the numeric bounds and the optional
  ;; vertical question. AutoLISP Spec -STYLE also lists Annotative.
  ;; The French abbreviated sequence is a structural match only, not
  ;; evidence for translating shortcuts in ALV-CMD-002.
  (let* ((french (equal "fr_FR" (advanced-option analysis :option-locale "fr_FR")))
         (cador (eq :clautolisp (command-target analysis)))
         (font (second values))
         (tt (and (stringp font) (search ".tt" font :test #'char-equal)))
         (tail (cddr args)) (data (cddr values)))
    (flet ((answer (arg)
             (let ((text (string-literal arg)))
               (cond ((or (member text '("_Y" "_YES") :test #'equalp)
                          (and french (member text '("O" "OUI") :test #'equalp))) "YES")
                     ((or (member text '("_N" "_NO" "N") :test #'equalp)
                          (and french (equalp text "NON"))) "NO")
                     (t (reference-choice analysis name arg '(("YES") ("NO"))))))))
      (when (and (not cador)
                 (or (reference-choice analysis name (first tail) '(("ANNOTATIVE" "_A" "_ANNOTATIVE")))
                     (and french (equalp "A" (string-literal (first tail))))))
        (let ((count (cond ((equal "NO" (answer (second tail))) 2)
                           ((and (equal "YES" (answer (second tail))) (answer (third tail))) 3)
                           (t (return-from style-dialogue-p nil)))))
          (setf tail (nthcdr count tail) data (nthcdr count data))))
      (let ((height (command-number (first data)))
            (width (command-number (second data)))
            (angle (command-number (third data))))
        (and (prompt-text-p (first args) (first values))
             (prompt-text-p (second args) font)
             (cond (tt (= 5 (length tail)))
                   (cador (= 6 (length tail)))
                   (t (<= 5 (length tail) 6)))
             height (<= 0 height) width (plusp width) angle (<= -85 angle 85)
             (every #'answer (cdddr tail)))))))

(defun undo-dialogue-p (analysis args marks state issue)
  ;; Cador undo.lisp %cmd-undo and undo-tests.lisp: Back consumes one
  ;; mark. Without one it asks whether to undo everything. Only carry
  ;; marks across paths that preserve the drawing facts.
  (let ((choice (reference-choice analysis "UNDO" (second args)
                                  '(("MARK" "_M" "_MARK") ("BACK" "_B" "_BACK")))))
    (flet ((remember (n)
             (when (plusp n)
               (setf (effect-state-facts state)
                     (list* :prompt-undo-marks n (effect-state-facts state))))
             t))
      (cond
        ((and (equal choice "MARK") (= 2 (length args))) (remember (1+ marks)))
        ((and (equal choice "BACK")
              (or (= 2 (length args))
                  (and (= 3 (length args))
                       (member (string-literal (third args))
                               '("_Y" "_YES" "_N" "_NO") :test #'equalp))))
         (cond ((plusp marks)
                (when (third args)
                  (funcall issue "ALV-CMD-010" (third args)
                           "UNDO Back reaches a mark. The confirmation can reach the next prompt"
                           :warning))
                (remember (1- marks)))
               ((null (third args))
                (funcall issue "ALV-CMD-005" (second args)
                         "Without a mark, UNDO Back may ask to undo everything. Check UNDOMARKS before rollback"
                         :warning)))
         t)))))
