;;;; probe-activex-step3a.lsp -- activex-emulation-3: what vlax-create-object answers for the
;;;; helper servers and for an unknown ProgID, on BricsCAD macOS / Linux. It only creates the
;;;; objects, and calls none of their methods. Set okw-result-file before loading. (2026-12-23)
(vl-load-com)
(close (open okw-result-file "w"))
(defun ax-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(ax-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " "
                (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "PLATFORM"))))
(foreach id '("WScript.Shell" "Scripting.FileSystemObject" "Scripting.Dictionary" "Clal.NoSuchServer")
  (ax-out (strcat "? " id))
  (setq r (vl-catch-all-apply 'vlax-create-object (list id)))
  (ax-out (strcat id " => " (if (vl-catch-all-error-p r)
                                (strcat "ERR " (vl-catch-all-error-message r))
                                (strcat (vl-prin1-to-string (type r)) " " (vl-prin1-to-string r))))))
(ax-out "done")
(princ)
