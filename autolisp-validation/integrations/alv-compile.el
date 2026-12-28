;;; alv-compile.el --- Validate an AutoLISP file from Emacs -*- lexical-binding: t; -*-
(require 'compile)

;;;###autoload
(defun alv-compile (file)
  "Check FILE with alva and navigate diagnostics with next-error."
  (interactive (list (read-file-name "Validate source or project: "
                                    nil buffer-file-name t)))
  (compile (concat "alva --advanced -- " (shell-quote-argument (expand-file-name file)))))

(provide 'alv-compile)
;;; alv-compile.el ends here
