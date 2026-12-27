;;;; probe-unknown-command.lsp -- COMMAND, COMMAND-S and VL-CMDF given an unknown
;;;; command, a bare English name under a French locale, and _LINE. Run
;;;; 2026-12-18 on AutoCAD 2022 accoreconsole and BricsCAD V25.2 (results/).
;;;; okw-result-file names the output file.
(setq f (open okw-result-file "w"))
(defun uc (label thunk / r)
  (setq r (vl-catch-all-apply thunk nil))
  (write-line (strcat label "\t" (if (vl-catch-all-error-p r) (strcat "ERROR " (vl-catch-all-error-message r)) (strcat "VALUE " (vl-prin1-to-string r)))
                      "\tCMDACTIVE " (vl-princ-to-string (getvar "CMDACTIVE"))) f))
(uc "command NOSUCHCMD" (function (lambda () (command "NOSUCHCMD"))))
(uc "command _NOSUCHCMD" (function (lambda () (command "_NOSUCHCMD"))))
(uc "command-s NOSUCHCMD" (function (lambda () (command-s "NOSUCHCMD"))))
(uc "command-s _NOSUCHCMD 0,0" (function (lambda () (command-s "_NOSUCHCMD" '(0 0)))))
(uc "vl-cmdf NOSUCHCMD" (function (lambda () (vl-cmdf "NOSUCHCMD"))))
(uc "vl-cmdf _NOSUCHCMD pts" (function (lambda () (vl-cmdf "_NOSUCHCMD" '(0 0) '(1 1) ""))))
(uc "command LINE (bare en)" (function (lambda () (command "LINE" '(0 0) '(1 1) ""))))
(uc "command-s LINE (bare en)" (function (lambda () (command-s "LINE" '(0 0) '(1 1) ""))))
(uc "vl-cmdf LINE (bare en)" (function (lambda () (vl-cmdf "LINE" '(0 0) '(1 1) ""))))
(uc "command-s _LINE" (function (lambda () (command-s "_LINE" '(0 0) '(1 1) ""))))
(uc "vl-cmdf _LINE" (function (lambda () (vl-cmdf "_LINE" '(0 0) '(1 1) ""))))
(uc "command _LINE" (function (lambda () (command "_LINE" '(0 0) '(1 1) ""))))
(write-line "DONE" f)
(close f)
(princ)
