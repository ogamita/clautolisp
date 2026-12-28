(in-package #:clautolisp.alv)

(defun check-drawing-command (analysis state args issue)
  ;; Unknown commands may change the drawing. Retain only proven facts.
  (let ((name (protocol-command analysis (first args)))
        (target (command-target analysis))
        (facts (effect-state-facts state)))
    (setf (effect-state-facts state) nil)
    (cond
      ((and (equal name "-LAYER") (member target '(:bricscad-v25 :bricscad-v26 :bricscad-v27))
            (member (string-literal (second args)) '("_F" "_FREEZE") :test #'string-equal))
       (let ((layer (string-literal (third args))) (current (getf facts :current-layer)))
         (when (and current layer (string-equal current layer))
           (funcall issue "ALV-CMD-016" (third args)
                    "Cannot freeze the current layer. Make another layer current first" :warning)))))))
