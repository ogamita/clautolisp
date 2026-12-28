(in-package #:clautolisp.alv)

(defun check-rule (id positive negative unknown)
  (dolist (dialect '("strict" "bricscad-v26"))
    (dolist (source (list positive negative unknown))
      (let* ((a (analyze-string source :dialect dialect :advanced t))
             (hit (find id (analysis-diagnostics a) :test #'equal :key #'finding-id)))
        (unless (if (equal positive source) (and hit (finding-span hit)) (null hit))
          (error "Unexpected ~A for ~A under ~A" id source dialect))))))

(defun phase-three-tests ()
  (check-rule "ALV-TYPE-001" "(sqrt \"x\")" "(sqrt 4)" "(sqrt x)")
  (check-rule "ALV-TYPE-002" "(strlen nil)" "(strlen \"s\")" "(strlen x)")
  (check-rule "ALV-TYPE-003" "(setq n (- 2 2)) (/ 1 n)" "(/ 1 4)" "(/ x y)")
  (check-rule "ALV-RES-001" "(setq f (open \"x\" \"r\")) (princ 1)"
              "(setq f (open \"x\" \"r\")) (if f (close f))" "(setq f (get-file))")
  (check-rule "ALV-RES-102" "(setq f (open \"x\" \"r\")) (close f) (close f)"
              "(setq f (open \"x\" \"r\")) (close f)" "(close f)")
  (check-rule "ALV-CAD-001" "(setvar \"CMDECHO\" 0)"
              "(setq old (getvar \"CMDECHO\")) (setvar \"CMDECHO\" 0) (setvar \"CMDECHO\" old)"
              "(setvar name 0)")
  (check-rule "ALV-CMD-005" "(command-s \"_.LINE\" '(1 2))"
              "(command-s \"_.LINE\" '(1 2) '(3 4) \"\")" "(command-s cmd)")
  (check-rule "ALV-CAD-003" "(defun *error* (e) (command \"_.UNDO\"))"
              "(defun *error* (e) (princ e))" "(defun h (e) (command name))")
  (check-rule "ALV-CAD-007"
              "(defun cb (r x) (getpoint)) (vlr-command-reactor nil '((:vlr-commandended . cb)))"
              "(defun cb (r x) (princ x)) (vlr-command-reactor nil '((:vlr-commandended . cb)))"
              "(defun cb (r x) (getpoint)) (vlr-command-reactor nil callbacks)")
  (assert (eq :warning (finding-severity (first (analysis-diagnostics
           (analyze-string "(/ 1 (getint))" :advanced t))))))
  (assert (null (analysis-diagnostics (analyze-string "(if nil (/ 1 0))" :advanced t))))
  (format t "ALV phase 3 tests passed.~%")
  :done)
