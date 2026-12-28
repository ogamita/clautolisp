(in-package #:clautolisp.alv)

(defun check-view-command (analysis target name args values facts state issue)
  (declare (ignorable state))
  (cond
    ((and (eq target :bricscad-v25) (equal name "-ANIMATIONEDITORPLAYBACK")
          (equal "closed" (getf facts :animation-panel))
          (equal "modify" (getf facts :camera-operation))
          (stringp (second values)) (plusp (length (second values)))
          (reference-choice analysis name (third args)
                            '(("PLAY" "_P" "_PLAY") ("RENDER" "_R" "_RENDER"))))
     (funcall issue "ALV-CMD-217" (third args)
              "Command-line playback cannot modify camera effects. Configure them in the Animation Editor before playback"
              :warning))
    ;; End of view checks.
    ))
